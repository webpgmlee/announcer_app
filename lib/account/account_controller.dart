import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:sqflite/sqflite.dart';

import '../data/session_repository.dart';
import '../providers.dart';
import 'account_config.dart';
import 'audio_backup.dart';
import 'backup_service.dart';
import 'cognito.dart';
import 's3_backup_store.dart';
import 'sign_in.dart';

/// 로그인한 계정의 클라우드 연결: Cognito ID와 그 사람의 백업 저장소.
class CloudSession {
  const CloudSession({
    required this.identityId,
    required this.store,
    this.audio,
  });
  final String identityId;
  final BackupStore store;

  /// 녹음 파일 백업 저장소.
  final AudioStore? audio;
}

abstract class CloudConnector {
  /// [relogin]은 로그인 토큰이 만료됐을 때 창 없이 새 토큰을 받는다 (없으면 null).
  Future<CloudSession> connect(
    IdentityLogin login, {
    Future<IdentityLogin?> Function()? relogin,
  });
}

/// Cognito로 ID와 임시 열쇠를 받아 S3 저장소를 만든다. 열쇠는 만료 5분 전에 새로 받는다.
/// 로그인 토큰(구글·카카오 ID 토큰, 네이버 개발자 토큰)은 열쇠보다 빨리 만료되므로,
/// 열쇠를 다시 받다가 거절되면 [relogin]으로 새 토큰을 받아 한 번 더 시도한다.
class CognitoCloudConnector implements CloudConnector {
  CognitoCloudConnector(this._config, [http.Client? client])
    : _http = client ?? http.Client();
  final AccountConfig _config;
  final http.Client _http;

  @override
  Future<CloudSession> connect(
    IdentityLogin login, {
    Future<IdentityLogin?> Function()? relogin,
  }) async {
    final cognito = CognitoClient(_http, _config);
    final identityId = await cognito.identityIdFor(login);
    var current = login;
    AwsCredentials? cached;
    Future<AwsCredentials> credentials() async {
      final c = cached;
      if (c != null &&
          c.expiration.isAfter(
            DateTime.now().add(const Duration(minutes: 5)),
          )) {
        return c;
      }
      try {
        return cached = await cognito.credentialsFor(identityId, current);
      } on BackupException {
        final fresh = relogin == null ? null : await relogin();
        if (fresh == null) rethrow;
        current = fresh;
        return cached = await cognito.credentialsFor(identityId, current);
      }
    }

    await credentials();
    final s3 = S3Client(
      _http,
      _config,
      identityId: identityId,
      credentials: credentials,
    );
    return CloudSession(
      identityId: identityId,
      store: S3BackupStore(s3),
      audio: S3AudioStore(s3),
    );
  }
}

final accountConfigProvider = Provider<AccountConfig>(
  (ref) => AccountConfig.fromEnvironment,
);

final signInsProvider = Provider<Map<AuthProvider, ProviderSignIn>>((ref) {
  final config = ref.watch(accountConfigProvider);
  return {
    AuthProvider.kakao: KakaoProviderSignIn(),
    AuthProvider.naver: NaverProviderSignIn(config),
    AuthProvider.google: GoogleProviderSignIn(config),
  };
});

final cloudConnectorProvider = Provider<CloudConnector>(
  (ref) => CognitoCloudConnector(ref.watch(accountConfigProvider)),
);

/// 백업에서 받은 녹음 파일을 둘 폴더.
final recordingsDirProvider = Provider<Future<Directory> Function()>(
  (ref) => SessionRepository.recordingsDirectory,
);

class AccountState {
  const AccountState({
    this.provider,
    this.name,
    this.photoUrl,
    this.lastBackupAt,
    this.busy = false,
    this.message,
    this.askRestore = false,
    this.audioBackup = false,
  });

  final AuthProvider? provider;
  final String? name;
  final String? photoUrl;
  final DateTime? lastBackupAt;
  final bool busy;

  /// 화면 아래에 잠깐 띄울 안내. 띄운 뒤 [AccountController.clearMessage].
  final String? message;

  /// 로그인 직후 원격 백업이 있어 "합칠까요?"를 물어야 할 때.
  final bool askRestore;

  /// 녹음 파일도 백업하는지 (이 폰 설정).
  final bool audioBackup;

  bool get signedIn => provider != null;

  AccountState copyWith({
    DateTime? lastBackupAt,
    bool? busy,
    String? message,
    bool clearMessage = false,
    bool? askRestore,
    bool? audioBackup,
  }) => AccountState(
    provider: provider,
    name: name,
    photoUrl: photoUrl,
    lastBackupAt: lastBackupAt ?? this.lastBackupAt,
    busy: busy ?? this.busy,
    message: clearMessage ? null : (message ?? this.message),
    askRestore: askRestore ?? this.askRestore,
    audioBackup: audioBackup ?? this.audioBackup,
  );
}

const _kProvider = 'account_provider';
const _kName = 'account_name';
const _kPhoto = 'account_photo';
const _kIdentity = 'account_identity';

const msgBackedUp = '백업했어요';
const msgBackupFailed = '백업하지 못했어요. 잠시 후 다시 시도해 주세요.';
const msgRestoreFailed = '백업을 불러오지 못했어요.';
const msgSignInFailed = '로그인하지 못했어요';
const msgDeleted = '계정 백업을 지웠어요';

final accountProvider = NotifierProvider<AccountController, AccountState>(
  AccountController.new,
);

/// 로그인·로그아웃과 백업. 계정 정보(방식·이름·사진·ID)는 이 폰 settings에만 두고 백업에는 넣지 않는다.
class AccountController extends Notifier<AccountState> {
  CloudSession? _session;

  Database get _db => ref.read(databaseProvider);
  BackupService? get _service => _session == null
      ? null
      : BackupService(
          _db,
          _session!.store,
          audio: _session!.audio,
          audioDir: ref.read(recordingsDirProvider),
        );

  @override
  AccountState build() {
    Future.microtask(_restoreSaved);
    return const AccountState();
  }

  Future<Map<String, String>> _saved() async => {
    for (final r in await _db.query(
      'settings',
      where: 'key IN (?, ?, ?, ?)',
      whereArgs: [_kProvider, _kName, _kPhoto, _kIdentity],
    ))
      r['key'] as String: r['value'] as String,
  };

  Future<void> _save(AuthProvider p, SignInResult r, String identityId) async {
    for (final e in {
      _kProvider: p.name,
      _kName: r.displayName ?? '',
      _kPhoto: r.photoUrl ?? '',
      _kIdentity: identityId,
    }.entries) {
      await _db.insert('settings', {
        'key': e.key,
        'value': e.value,
      }, conflictAlgorithm: ConflictAlgorithm.replace);
    }
  }

  Future<void> _forget() => _db.delete(
    'settings',
    where: 'key IN (?, ?, ?, ?)',
    whereArgs: [_kProvider, _kName, _kPhoto, _kIdentity],
  );

  void _signedIn(
    AuthProvider p,
    SignInResult r,
    DateTime? last, {
    bool askRestore = false,
    bool audioBackup = false,
  }) {
    state = AccountState(
      provider: p,
      name: r.displayName,
      photoUrl: r.photoUrl,
      lastBackupAt: last,
      askRestore: askRestore,
      audioBackup: audioBackup,
    );
  }

  /// 로그인 토큰이 만료됐을 때 창 없이 새로 받는 방법.
  Future<IdentityLogin?> Function() _relogin(AuthProvider p) =>
      () async => (await ref.read(signInsProvider)[p]!.restore())?.login;

  /// 앱을 켤 때: 전에 로그인했으면 창 없이 다시 로그인한다.
  Future<void> _restoreSaved() async {
    final saved = await _saved();
    final p = AuthProvider.values
        .where((x) => x.name == saved[_kProvider])
        .firstOrNull;
    if (p == null || !ref.read(accountConfigProvider).isReady(p)) return;
    try {
      final r = await ref.read(signInsProvider)[p]!.restore();
      if (r == null) {
        await _forget();
        return;
      }
      _session = await ref
          .read(cloudConnectorProvider)
          .connect(r.login, relogin: _relogin(p));
      if (!ref.mounted) return;
      _signedIn(
        p,
        r,
        await _service!.lastBackupAt(),
        audioBackup: await audioBackupEnabled(_db),
      );
    } on Exception {
      // 오프라인 등: 다음에 켤 때 다시 시도한다. 기록은 그대로다.
    }
  }

  Future<void> signIn(AuthProvider p) async {
    if (state.busy || !ref.read(accountConfigProvider).isReady(p)) return;
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final r = await ref.read(signInsProvider)[p]!.signIn();
      _session = await ref
          .read(cloudConnectorProvider)
          .connect(r.login, relogin: _relogin(p));
      await _save(p, r, _session!.identityId);
      final hasRemote = await _service!.hasRemote();
      _signedIn(
        p,
        r,
        await _service!.lastBackupAt(),
        askRestore: hasRemote,
        audioBackup: await audioBackupEnabled(_db),
      );
    } on SignInCancelled {
      state = state.copyWith(busy: false);
    } catch (_) {
      _session = null;
      state = const AccountState(message: msgSignInFailed);
    }
  }

  Future<void> backupNow() async {
    final s = _service;
    if (s == null || state.busy) return;
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      final at = await s.backup();
      _refreshLists();
      state = state.copyWith(
        busy: false,
        lastBackupAt: at,
        message: msgBackedUp,
      );
    } catch (_) {
      state = state.copyWith(busy: false, message: msgBackupFailed);
    }
  }

  /// 원격 백업을 불러와 이 폰 기록과 합친다.
  Future<void> restore() async {
    final s = _service;
    if (s == null || state.busy) return;
    state = state.copyWith(busy: true, askRestore: false, clearMessage: true);
    try {
      final r = await s.restore();
      _refreshLists();
      state = state.copyWith(
        busy: false,
        message: r == null
            ? '불러올 백업이 없어요'
            : '백업을 합쳤어요 (새로 ${r.added}개, 바뀐 것 ${r.updated}개)',
      );
    } catch (_) {
      state = state.copyWith(busy: false, message: msgRestoreFailed);
    }
  }

  Future<void> declineRestore() async =>
      state = state.copyWith(askRestore: false);

  Future<void> signOut() async {
    final p = state.provider;
    if (p != null) {
      try {
        await ref.read(signInsProvider)[p]!.signOut();
      } on Exception {
        // 회사 쪽 로그아웃이 실패해도 이 앱에서는 로그아웃한다.
      }
    }
    _session = null;
    await _forget();
    state = const AccountState();
  }

  Future<void> deleteBackup() async {
    final s = _service;
    if (s == null || state.busy) return;
    state = state.copyWith(busy: true, clearMessage: true);
    try {
      await s.deleteRemote();
      state = AccountState(
        provider: state.provider,
        name: state.name,
        photoUrl: state.photoUrl,
        message: msgDeleted,
        audioBackup: state.audioBackup,
      );
    } catch (_) {
      state = state.copyWith(busy: false, message: msgBackupFailed);
    }
  }

  /// 앱이 뒤로 갈 때: 로그인했고 바뀐 기록이 있으면 조용히 올린다.
  Future<void> autoBackup() async {
    final s = _service;
    if (s == null || state.busy) return;
    // 자동 백업 중에도 busy를 켜서, 그동안 "백업 지우기"나 "불러오기"가 겹쳐 돌지 않게 한다.
    state = state.copyWith(busy: true);
    try {
      if (!await s.needsBackup()) return;
      final at = await s.backup();
      if (ref.mounted) state = state.copyWith(lastBackupAt: at);
    } catch (_) {
      // 자동 백업 실패는 알리지 않는다. 다음 기회에 다시 올린다.
    } finally {
      if (ref.mounted) state = state.copyWith(busy: false);
    }
  }

  /// 녹음 파일 백업 켜기·끄기. 켜면 바로 백업해 이 폰 녹음을 올린다.
  /// 끄면 그 뒤로 올리거나 받지 않는다 (이미 올린 파일은 "백업 지우기"로 지운다).
  Future<void> setAudioBackup(bool on) async {
    if (state.busy) return;
    await setAudioBackupEnabled(_db, on);
    state = state.copyWith(audioBackup: on);
    if (on) await backupNow();
  }

  void clearMessage() => state = state.copyWith(clearMessage: true);

  void _refreshLists() {
    ref.invalidate(scriptsProvider);
    ref.invalidate(foldersProvider);
    ref.invalidate(allSessionsProvider);
    ref.invalidate(practiceStatsProvider);
    ref.invalidate(sessionsForScriptProvider);
    ref.invalidate(challengeBestProvider);
  }
}

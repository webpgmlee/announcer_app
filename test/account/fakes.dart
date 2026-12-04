import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:announcer_app/account/account_config.dart';
import 'package:announcer_app/account/account_controller.dart';
import 'package:announcer_app/account/audio_backup.dart';
import 'package:announcer_app/account/cognito.dart';
import 'package:announcer_app/account/s3_backup_store.dart';
import 'package:announcer_app/account/sign_in.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// 메모리에 백업 파일 하나를 들고 있는 가짜 저장소. [fail]이면 모든 호출이 실패한다.
class FakeBackupStore implements BackupStore {
  Uint8List? data;
  bool fail = false;
  int calls = 0;
  int deletes = 0;

  /// 있으면 write가 이 신호를 기다린다 (백업이 오래 걸리는 상황).
  Completer<void>? gate;

  void _check() {
    calls++;
    if (fail) throw const BackupException('offline');
  }

  @override
  Future<Uint8List?> read() async {
    _check();
    return data;
  }

  @override
  Future<void> write(Uint8List d) async {
    _check();
    await gate?.future;
    data = d;
  }

  @override
  Future<void> delete() async {
    _check();
    deletes++;
    data = null;
  }
}

/// 메모리에 녹음 파일들을 들고 있는 가짜 저장소.
class FakeAudioStore implements AudioStore {
  final files = <String, Uint8List>{};
  bool fail = false;

  void _check() {
    if (fail) throw const BackupException('offline');
  }

  @override
  Future<Set<String>> list() async {
    _check();
    return files.keys.toSet();
  }

  @override
  Future<Uint8List?> get(String uid) async {
    _check();
    return files[uid];
  }

  @override
  Future<void> put(String uid, Uint8List data) async {
    _check();
    files[uid] = data;
  }

  @override
  Future<void> delete(String uid) async {
    _check();
    files.remove(uid);
  }
}

/// 가짜 로그인 방식들과 가짜 클라우드 연결.
class FakeAccount {
  FakeAccount(this.cloud, {this.config = kakaoReady, Directory? recordings})
    : recordings = recordings ?? Directory.systemTemp;
  final FakeBackupStore cloud;
  final audio = FakeAudioStore();

  /// 백업에서 받은 녹음 파일을 둘 폴더.
  final Directory recordings;
  final AccountConfig config;
  final signIns = {for (final p in AuthProvider.values) p: FakeSignIn(p)};

  static const kakaoReady = AccountConfig(
    kakaoNativeAppKey: 'k',
    cognitoIdentityPoolId: 'pool',
    cognitoRegion: 'ap-northeast-2',
    s3Bucket: 'bucket',
  );

  List<Override> get overrides => [
    accountConfigProvider.overrideWithValue(config),
    signInsProvider.overrideWithValue(signIns),
    cloudConnectorProvider.overrideWithValue(FakeConnector(cloud, audio)),
    recordingsDirProvider.overrideWithValue(() async => recordings),
  ];
}

class FakeSignIn implements ProviderSignIn {
  FakeSignIn(this.provider);
  @override
  final AuthProvider provider;
  bool cancel = false;
  bool fail = false;
  bool signedOut = false;
  bool restoreThrows = false;
  int calls = 0;

  SignInResult get _result => const SignInResult(
    login: OidcLogin(issuer: 'kauth.kakao.com', idToken: 'tok'),
    displayName: '홍길동',
  );

  @override
  Future<SignInResult> signIn() async {
    calls++;
    if (cancel) throw const SignInCancelled();
    if (fail) throw Exception('네트워크');
    return _result;
  }

  @override
  Future<SignInResult?> restore() async {
    if (restoreThrows) throw Exception('offline');
    return signedOut ? null : _result;
  }

  @override
  Future<void> signOut() async => signedOut = true;
}

class FakeConnector implements CloudConnector {
  FakeConnector(this.store, [this.audio]);
  final FakeBackupStore store;
  final FakeAudioStore? audio;

  @override
  Future<CloudSession> connect(
    IdentityLogin login, {
    Future<IdentityLogin?> Function()? relogin,
  }) async => CloudSession(
    identityId: 'ap-northeast-2:who',
    store: store,
    audio: audio,
  );
}

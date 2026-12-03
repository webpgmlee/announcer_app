import 'dart:typed_data';

import 'package:announcer_app/account/account_config.dart';
import 'package:announcer_app/account/account_controller.dart';
import 'package:announcer_app/account/cognito.dart';
import 'package:announcer_app/account/s3_backup_store.dart';
import 'package:announcer_app/account/sign_in.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

/// 메모리에 백업 파일 하나를 들고 있는 가짜 저장소. [fail]이면 모든 호출이 실패한다.
class FakeBackupStore implements BackupStore {
  Uint8List? data;
  bool fail = false;
  int calls = 0;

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
    data = d;
  }

  @override
  Future<void> delete() async {
    _check();
    data = null;
  }
}

/// 가짜 로그인 방식들과 가짜 클라우드 연결.
class FakeAccount {
  FakeAccount(this.cloud, {this.config = kakaoReady});
  final FakeBackupStore cloud;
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
    cloudConnectorProvider.overrideWithValue(FakeConnector(cloud)),
  ];
}

class FakeSignIn implements ProviderSignIn {
  FakeSignIn(this.provider);
  @override
  final AuthProvider provider;
  bool cancel = false;
  bool fail = false;
  bool signedOut = false;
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
  Future<SignInResult?> restore() async => signedOut ? null : _result;

  @override
  Future<void> signOut() async => signedOut = true;
}

class FakeConnector implements CloudConnector {
  FakeConnector(this.store);
  final FakeBackupStore store;

  @override
  Future<CloudSession> connect(IdentityLogin login) async =>
      CloudSession(identityId: 'ap-northeast-2:who', store: store);
}

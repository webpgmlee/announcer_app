import 'package:announcer_app/account/account_config.dart';
import 'package:announcer_app/account/account_controller.dart';
import 'package:announcer_app/account/backup_service.dart';
import 'package:announcer_app/account/cognito.dart';
import 'package:announcer_app/account/sign_in.dart';
import 'package:announcer_app/data/models.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import 'backup_service_test.dart' show FakeBackupStore;

void main() {
  late TestStore store;
  late FakeBackupStore cloud;
  late FakeAccount fake;
  setUp(() async {
    store = await TestStore.open();
    cloud = FakeBackupStore();
    fake = FakeAccount(cloud);
  });
  tearDown(() => store.close());

  ProviderContainer container() {
    final c = ProviderContainer(
      overrides: [...store.overrides, ...fake.overrides],
    );
    addTearDown(c.dispose);
    return c;
  }

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 50));

  test('로그인하면 방식·이름이 남고, 원격 백업이 있으면 합칠지 묻는다', () async {
    final other = await TestStore.open();
    addTearDown(other.close);
    await other.scripts.add(
      Script(title: '다른 폰', body: '가', createdAt: DateTime(2026)),
    );
    await BackupService(other.db, cloud).backup();

    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.kakao);
    final s = c.read(accountProvider);
    expect(s.signedIn, isTrue);
    expect(s.provider, AuthProvider.kakao);
    expect(s.name, '홍길동');
    expect(s.askRestore, isTrue);

    await c.read(accountProvider.notifier).restore();
    expect(c.read(accountProvider).askRestore, isFalse);
    expect(c.read(accountProvider).message, startsWith('백업을 합쳤어요'));
    expect((await store.scripts.all()).map((x) => x.title), contains('다른 폰'));
  });

  test('키가 없는 방식은 눌러도 로그인하지 않는다', () async {
    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.naver);
    expect(c.read(accountProvider).signedIn, isFalse);
    expect(fake.signIns[AuthProvider.naver]!.calls, 0);
  });

  test('로그인을 취소하면 메시지 없이 그대로', () async {
    fake.signIns[AuthProvider.kakao]!.cancel = true;
    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.kakao);
    expect(c.read(accountProvider).signedIn, isFalse);
    expect(c.read(accountProvider).message, isNull);
  });

  test('로그인에 실패하면 "로그인하지 못했어요"', () async {
    fake.signIns[AuthProvider.kakao]!.fail = true;
    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.kakao);
    expect(c.read(accountProvider).message, '로그인하지 못했어요');
  });

  test('지금 백업: 성공하면 "백업했어요"와 마지막 백업 시각, 실패하면 안내', () async {
    final c = container();
    final n = c.read(accountProvider.notifier);
    await n.signIn(AuthProvider.kakao);
    await n.backupNow();
    expect(c.read(accountProvider).message, '백업했어요');
    expect(c.read(accountProvider).lastBackupAt, isNotNull);

    cloud.fail = true;
    await n.backupNow();
    expect(c.read(accountProvider).message, '백업하지 못했어요. 잠시 후 다시 시도해 주세요.');
  });

  test('로그인하지 않았으면 자동 백업은 저장소를 부르지 않는다', () async {
    final c = container();
    await store.scripts.add(
      Script(title: '원고', body: '가', createdAt: DateTime(2026)),
    );
    await c.read(accountProvider.notifier).autoBackup();
    expect(cloud.calls, 0);
  });

  test('로그인했고 바뀐 게 있으면 자동 백업한다', () async {
    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.kakao);
    await c.read(accountProvider.notifier).declineRestore();
    await store.scripts.add(
      Script(title: '원고', body: '가', createdAt: DateTime(2026)),
    );
    await c.read(accountProvider.notifier).autoBackup();
    expect(cloud.data, isNotNull);
  });

  test('로그아웃하면 계정 정보만 지우고 원고는 그대로', () async {
    await store.scripts.add(
      Script(title: '원고', body: '가', createdAt: DateTime(2026)),
    );
    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.kakao);
    await c.read(accountProvider.notifier).signOut();
    expect(c.read(accountProvider).signedIn, isFalse);
    expect(fake.signIns[AuthProvider.kakao]!.signedOut, isTrue);
    expect((await store.scripts.all()).length, 1);
    final c2 = container();
    c2.read(accountProvider);
    await settle();
    expect(c2.read(accountProvider).signedIn, isFalse);
  });

  test('앱을 다시 켜면 조용히 다시 로그인한다', () async {
    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.kakao);
    final c2 = container();
    c2.read(accountProvider);
    await settle();
    expect(c2.read(accountProvider).signedIn, isTrue);
    expect(c2.read(accountProvider).name, '홍길동');
  });

  test('백업 지우기', () async {
    final c = container();
    final n = c.read(accountProvider.notifier);
    await n.signIn(AuthProvider.kakao);
    await n.backupNow();
    await n.deleteBackup();
    expect(cloud.data, isNull);
    expect(c.read(accountProvider).message, '계정 백업을 지웠어요');
  });
}

/// 가짜 로그인 방식들과 가짜 클라우드 연결.
class FakeAccount {
  FakeAccount(this.cloud);
  final FakeBackupStore cloud;
  final signIns = {for (final p in AuthProvider.values) p: FakeSignIn(p)};

  static const config = AccountConfig(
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

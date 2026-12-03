import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:announcer_app/account/account_config.dart';
import 'package:announcer_app/account/account_controller.dart';
import 'package:announcer_app/account/backup_service.dart';
import 'package:announcer_app/data/models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';
import 'fakes.dart';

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

  test('백업 파일이 깨져 있어도 안내를 띄우고 버튼이 다시 살아난다', () async {
    final c = container();
    final n = c.read(accountProvider.notifier);
    await n.signIn(AuthProvider.kakao);
    // 버전은 맞지만 칸이 빠진 백업 (TypeError가 나는 모양)
    cloud.data = Uint8List.fromList(gzip.encode(utf8.encode('{"version":1}')));
    await n.backupNow();
    expect(c.read(accountProvider).busy, isFalse);
    expect(c.read(accountProvider).message, '백업하지 못했어요. 잠시 후 다시 시도해 주세요.');
    await n.restore();
    expect(c.read(accountProvider).busy, isFalse);
    expect(c.read(accountProvider).message, '백업을 불러오지 못했어요.');
  });

  test('앱을 켤 때 다시 로그인이 연결 오류로 실패해도 계정을 잊지 않는다', () async {
    final c = container();
    await c.read(accountProvider.notifier).signIn(AuthProvider.kakao);
    fake.signIns[AuthProvider.kakao]!.restoreThrows = true;
    final c2 = container();
    c2.read(accountProvider);
    await settle();
    expect(c2.read(accountProvider).signedIn, isFalse);
    fake.signIns[AuthProvider.kakao]!.restoreThrows = false;
    final c3 = container();
    c3.read(accountProvider);
    await settle();
    expect(c3.read(accountProvider).signedIn, isTrue);
  });

  test('자동 백업이 도는 동안 다른 버튼(백업 지우기·불러오기)은 겹쳐 돌지 않는다', () async {
    final c = container();
    final n = c.read(accountProvider.notifier);
    await n.signIn(AuthProvider.kakao);
    await n.declineRestore();
    await store.scripts.add(
      Script(title: '원고', body: '가', createdAt: DateTime(2026)),
    );
    cloud.gate = Completer<void>();
    final running = n.autoBackup();
    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(c.read(accountProvider).busy, isTrue);
    await n.deleteBackup();
    await n.restore();
    cloud.gate!.complete();
    await running;
    expect(cloud.deletes, 0);
    expect(cloud.data, isNotNull);
    expect(c.read(accountProvider).busy, isFalse);
  });
}

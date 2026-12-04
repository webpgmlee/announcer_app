import 'package:announcer_app/account/account_config.dart';
import 'package:announcer_app/account/audio_backup.dart';
import 'package:announcer_app/account/backup_service.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/screens/settings_screen.dart';
import 'package:announcer_app/theme.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../account/fakes.dart';
import '../helpers.dart';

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

  Future<void> pump(WidgetTester tester, {AccountConfig? config}) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1400);
    addTearDown(tester.view.reset);
    if (config != null) fake = FakeAccount(cloud, config: config);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [...store.overrides, ...fake.overrides],
        child: MaterialApp(theme: buildTheme(), home: const SettingsScreen()),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('키가 없으면 세 버튼 모두 준비 중이고 눌러도 로그인하지 않는다', (tester) async {
    await pump(tester, config: const AccountConfig());
    expect(
      find.text('로그인하면 원고와 연습 기록을 내 계정에 백업해요. 녹음 파일은 원할 때만 올려요.'),
      findsOneWidget,
    );
    for (final label in [
      '카카오로 시작하기 · 준비 중',
      '네이버로 시작하기 · 준비 중',
      'Google로 시작하기 · 준비 중',
    ]) {
      expect(find.text(label), findsOneWidget);
    }
    await tester.tap(find.text('카카오로 시작하기 · 준비 중'));
    await tester.pumpAndSettle();
    expect(fake.signIns[AuthProvider.kakao]!.calls, 0);
  });

  testWidgets('카카오 키가 있으면 누르면 로그인되고 이름·마지막 백업이 보인다', (tester) async {
    await pump(tester);
    expect(find.text('카카오로 시작하기'), findsOneWidget);
    await tester.tap(find.text('카카오로 시작하기'));
    await tester.pumpAndSettle();
    expect(find.text('홍길동 · 카카오'), findsOneWidget);
    expect(find.text('아직 백업하지 않았어요'), findsOneWidget);
    await tester.tap(find.text('지금 백업'));
    await tester.pumpAndSettle();
    expect(find.text('백업했어요'), findsOneWidget);
    expect(find.textContaining('마지막 백업'), findsOneWidget);
  });

  testWidgets('원격 백업이 있으면 합칠지 묻고, 합치기를 누르면 불러온다', (tester) async {
    final other = await TestStore.open();
    addTearDown(other.close);
    await tester.runAsync(() async {
      await other.scripts.add(
        Script(title: '다른 폰 원고', body: '가', createdAt: DateTime(2026)),
      );
      await BackupService(other.db, cloud).backup();
    });
    await pump(tester);
    await tester.tap(find.text('카카오로 시작하기'));
    await tester.pumpAndSettle();
    expect(find.text('백업을 불러와 이 폰 기록과 합칠까요?'), findsOneWidget);
    await tester.tap(find.text('합치기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('백업을 합쳤어요'), findsOneWidget);
    expect(
      (await store.scripts.all()).map((s) => s.title),
      contains('다른 폰 원고'),
    );
  });

  testWidgets('백업 지우기는 확인을 받는다', (tester) async {
    await pump(tester);
    await tester.tap(find.text('카카오로 시작하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('지금 백업'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('백업 지우기'));
    await tester.pumpAndSettle();
    expect(find.text('계정 백업을 지울까요? 이 폰 기록은 그대로 남아요.'), findsOneWidget);
    await tester.tap(find.text('지우기'));
    await tester.pumpAndSettle();
    expect(cloud.data, isNull);
  });

  testWidgets('녹음 파일 백업은 꺼져 있고, 켜면 저장하고 바로 백업한다', (tester) async {
    await pump(tester);
    expect(find.byKey(const ValueKey('audio-backup')), findsNothing);
    await tester.tap(find.text('카카오로 시작하기'));
    await tester.pumpAndSettle();
    final toggle = find.byKey(const ValueKey('audio-backup'));
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(cloud.data, isNull);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isTrue);
    expect(await audioBackupEnabled(store.db), isTrue);
    expect(cloud.data, isNotNull);
    await tester.tap(toggle);
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(toggle).value, isFalse);
    expect(await audioBackupEnabled(store.db), isFalse);
  });

  testWidgets('로그아웃하면 다시 로그인 버튼이 보인다', (tester) async {
    await pump(tester);
    await tester.tap(find.text('카카오로 시작하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    expect(find.text('카카오로 시작하기'), findsOneWidget);
  });

  testWidgets('개인정보 문구와 개인정보처리방침 (문의처 링크)', (tester) async {
    await pump(tester);
    expect(find.text('음성 인식은 폰 안에서만 처리해요.'), findsOneWidget);
    expect(
      find.textContaining('녹음 파일은 "녹음 파일도 백업"을 켰을 때만 올려요.'),
      findsOneWidget,
    );
    await tester.tap(find.text('개인정보처리방침'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '개인정보처리방침'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.textContaining('github.com/webpgmlee/announcer_app/issues'),
      300,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(
      find.textContaining('github.com/webpgmlee/announcer_app/issues'),
      findsOneWidget,
    );
  });
}

import 'package:announcer_app/analysis/pitch.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/screens/practice_calendar_screen.dart';
import 'package:announcer_app/theme.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late TestStore store;
  setUp(() async => store = await TestStore.open());
  tearDown(() => store.close());

  final now = DateTime(2026, 12, 4, 15);

  Future<void> record(int scriptId, DateTime at) => store.sessions.add(
    PracticeSession(
      scriptId: scriptId,
      audioPath: '',
      elapsed: const Duration(seconds: 40),
      syllablesPerMinute: 340,
      pitch: const [PitchPoint(t: Duration.zero, hz: 200)],
      createdAt: at,
    ),
  );

  Future<void> pump(WidgetTester tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(400, 1000);
    addTearDown(tester.view.reset);
    final id = await store.scripts.add(
      Script(title: '금리 원고', body: '가 나', createdAt: DateTime(2026)),
    );
    for (final t in [
      DateTime(2026, 12, 1, 9),
      DateTime(2026, 12, 1, 21),
      DateTime(2026, 12, 2, 8),
      DateTime(2026, 12, 3, 8),
      DateTime(2026, 12, 4, 10, 5),
      DateTime(2026, 11, 20, 8),
    ]) {
      await record(id, t);
    }
    await tester.pumpWidget(
      ProviderScope(
        overrides: store.overrides,
        child: MaterialApp(
          theme: buildTheme(),
          home: PracticeCalendarScreen(now: now),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Finder inKey(String key, Finder f) =>
      find.descendant(of: find.byKey(ValueKey(key)), matching: f);

  testWidgets('이번 달 달력과 월간 연습량 (녹음 수, 연습한 날, 가장 긴 연속)', (tester) async {
    await pump(tester);
    expect(find.widgetWithText(AppBar, '연습 기록'), findsOneWidget);
    expect(find.text('2026년 12월'), findsOneWidget);
    expect(inKey('stat-total', find.text('5회')), findsOneWidget);
    expect(inKey('stat-days', find.text('4일')), findsOneWidget);
    expect(inKey('stat-streak', find.text('4일')), findsOneWidget);
    for (final d in ['월', '화', '수', '목', '금', '토', '일']) {
      expect(find.text(d), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('day-2026-12-31')), findsOneWidget);
    // 오늘(4일)이 골라져 있고 그날 녹음이 아래에 보인다.
    expect(find.text('12월 4일 (금) · 1회'), findsOneWidget);
    expect(find.text('금리 원고'), findsOneWidget);
  });

  testWidgets('이전 달·다음 달로 옮긴다', (tester) async {
    await pump(tester);
    await tester.tap(find.byTooltip('이전 달'));
    await tester.pumpAndSettle();
    expect(find.text('2026년 11월'), findsOneWidget);
    expect(inKey('stat-total', find.text('1회')), findsOneWidget);
    await tester.tap(find.byTooltip('다음 달'));
    await tester.tap(find.byTooltip('다음 달'));
    await tester.pumpAndSettle();
    expect(find.text('2027년 1월'), findsOneWidget);
    expect(inKey('stat-total', find.text('0회')), findsOneWidget);
  });

  testWidgets('년/월을 눌러 다른 해·달을 고른다', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('month-picker')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('이전 해'));
    await tester.pumpAndSettle();
    expect(find.text('2025년'), findsOneWidget);
    await tester.tap(find.text('3월'));
    await tester.pumpAndSettle();
    expect(find.text('2025년 3월'), findsOneWidget);
  });

  testWidgets('날짜를 누르면 그날 녹음이 보이고, 녹음을 누르면 결과 화면이 열린다', (tester) async {
    await pump(tester);
    await tester.tap(find.byKey(const ValueKey('day-2026-12-01')));
    await tester.pumpAndSettle();
    expect(find.text('12월 1일 (화) · 2회'), findsOneWidget);
    expect(find.text('금리 원고'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('day-2026-12-05')));
    await tester.pumpAndSettle();
    expect(find.text('이날은 연습하지 않았어요'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('day-2026-12-04')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('금리 원고'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '금리 원고'), findsOneWidget);
  });
}

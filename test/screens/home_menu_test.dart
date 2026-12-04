import 'package:announcer_app/analysis/pitch.dart';
import 'package:announcer_app/data/models.dart';
import 'package:announcer_app/screens/home_tab.dart';
import 'package:announcer_app/widgets/logo.dart';
import 'package:announcer_app/analysis/language.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers.dart';

void main() {
  late TestStore store;
  setUp(() async => store = await TestStore.open());
  tearDown(() => store.close());

  testWidgets('시작 화면 뒤에 메뉴 네 개가 보인다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1100);
    addTearDown(tester.view.reset);
    await store.pumpApp(tester);
    expect(_nameLabel, findsOneWidget);
    for (final label in ['발음연습', '원고관리', '녹음관리', '퍼펙트딕션']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('준비 중'), findsNothing);
    expect(find.textContaining('점수'), findsNothing);
  });

  testWidgets('홈: 로고, 인사말 없음, 연습 중 원고 이어하기, 원고 수·난이도, 녹음 빠르기, 별', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1100);
    addTearDown(tester.view.reset);
    final a = await store.scripts.add(Script(
        title: '초급 · 추석 앞둔 전통시장', body: '전통시장이 붐빕니다.', difficulty: 1, createdAt: DateTime(2026)));
    await store.scripts.add(Script(title: '고급 · 금리', body: '금리를 동결했습니다.', difficulty: 3, createdAt: DateTime(2026)));
    await store.sessions.add(PracticeSession(
        scriptId: a,
        audioPath: 'x.wav',
        elapsed: const Duration(seconds: 5),
        syllablesPerMinute: 338,
        pitch: const [PitchPoint(t: Duration.zero, hz: 200)],
        createdAt: DateTime(2026, 11, 25)));
    await store.pumpApp(tester);
    expect(_nameLabel, findsOneWidget);
    expect(find.text('오늘도 또렷하게, 온에어.'), findsNothing);
    expect(find.text('어떤 연습을 해볼까요?'), findsNothing);
    expect(find.text('연습 중 1'), findsOneWidget);
    expect(find.text('이어하기 · 추석 앞둔 전통시장'), findsOneWidget);
    expect(find.text('초급 1 · 중급 0 · 고급 1'), findsOneWidget);
    expect(find.textContaining('338'), findsOneWidget);
    expect(find.text('목표 350 · 최근 1회'), findsOneWidget);
    expect(find.text('★ 0 / 45'), findsOneWidget);

    // 화살표는 최근 연습 원고로 바로 녹음 화면을 연다.
    await tester.tap(find.byTooltip('이어하기'));
    await tester.pumpAndSettle();
    expect(find.text('ON AIR'), findsOneWidget);
  });

  testWidgets('아래 탭 막대 없이, 카드를 누르면 원고관리·녹음관리·퍼펙트딕션이 열리고 뒤로 가면 홈', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1100);
    addTearDown(tester.view.reset);
    await store.pumpApp(tester);
    expect(find.byKey(const ValueKey('nav-0')), findsNothing);

    await tester.tap(find.text('원고관리'));
    await tester.pumpAndSettle();
    expect(find.text('연습할 원고를 붙여넣어 주세요'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('녹음관리'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '녹음관리'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('퍼펙트딕션'));
    await tester.pumpAndSettle();
    expect(find.text('딕션 챌린지'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('practice-hero')), findsOneWidget);
  });

  testWidgets('설정 버튼: 내 연습 요약과 화면 테마가 한 화면에 있다', (tester) async {
    await store.pumpApp(tester);
    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '설정'), findsOneWidget);
    expect(find.text('내 연습'), findsOneWidget);
    expect(find.text('연습한 원고'), findsOneWidget);
    expect(find.text('모은 별'), findsOneWidget);
    expect(find.text('화면 테마'), findsOneWidget);
    expect(find.text('기기 설정에 맞춤'), findsOneWidget);
    expect(find.text('라이트'), findsOneWidget);
    expect(find.text('다크'), findsOneWidget);
  });

  testWidgets('홈의 원고관리 카드를 누르면 원고관리가 열린다', (tester) async {
    await store.pumpApp(tester);
    await tester.tap(find.text('원고관리'));
    await tester.pumpAndSettle();
    expect(find.text('연습할 원고를 붙여넣어 주세요'), findsOneWidget);
  });

  testWidgets('가로 화면에서도 넘치지 않는다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(844, 390);
    addTearDown(tester.view.reset);
    await store.pumpApp(tester);
    expect(tester.takeException(), isNull);
    expect(_nameLabel, findsOneWidget);
  });

  testWidgets('발음연습: 원고를 고르면 온에어 녹음 화면이 열린다', (tester) async {
    await store.scripts.add(
      Script(
        title: '9시 뉴스',
        body: '시청자 여러분, 안녕하십니까.',
        createdAt: DateTime(2026),
      ),
    );
    await store.pumpApp(tester);
    await tester.tap(find.text('발음연습'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('9시 뉴스'));
    await tester.pumpAndSettle();
    expect(find.text('온에어.'), findsOneWidget);
    expect(find.text('ON AIR'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('9시 뉴스'), findsOneWidget);
  });

  testWidgets('발음연습: 폴더 칩으로 원고를 거른다', (tester) async {
    final news = await store.folders.add('뉴스');
    await store.scripts.add(
      Script(
        title: '뉴스 원고',
        body: '뉴스입니다',
        folderId: news,
        createdAt: DateTime(2026),
      ),
    );
    await store.scripts.add(
      Script(title: '자유 원고', body: '자유입니다', createdAt: DateTime(2026)),
    );
    await store.pumpApp(tester);
    await tester.tap(find.text('발음연습'));
    await tester.pumpAndSettle();
    expect(find.text('뉴스 원고'), findsOneWidget);
    expect(find.text('자유 원고'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, '뉴스'));
    await tester.pumpAndSettle();
    expect(find.text('뉴스 원고'), findsOneWidget);
    expect(find.text('자유 원고'), findsNothing);
    await tester.tap(find.widgetWithText(ChoiceChip, '폴더 없음'));
    await tester.pumpAndSettle();
    expect(find.text('뉴스 원고'), findsNothing);
    expect(find.text('자유 원고'), findsOneWidget);
  });

  testWidgets('발음연습: 원고가 없으면 원고관리로 안내한다', (tester) async {
    await store.pumpApp(tester);
    await tester.tap(find.text('발음연습'));
    await tester.pumpAndSettle();
    expect(find.text('연습할 원고가 없어요'), findsOneWidget);
    await tester.tap(find.text('원고관리로 가기'));
    await tester.pumpAndSettle();
    expect(find.text('연습할 원고를 붙여넣어 주세요'), findsOneWidget);
  });

  testWidgets('퍼펙트딕션을 누르면 도전 목록이 열린다', (tester) async {
    await store.pumpApp(tester);
    await tester.tap(find.text('퍼펙트딕션'));
    await tester.pumpAndSettle();
    expect(find.text('딕션 챌린지'), findsOneWidget);
    expect(find.text('곧 만나요'), findsNothing);
  });

  testWidgets('화면 테마: 기본은 기기 설정, 다크를 고르면 바로 바뀌고 저장된다', (tester) async {
    await store.pumpApp(tester);
    MaterialApp app() => tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app().themeMode, ThemeMode.system);
    expect(app().darkTheme, isNotNull);

    await tester.tap(find.byTooltip('설정'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('다크'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('다크'));
    await tester.pumpAndSettle();

    expect(app().themeMode, ThemeMode.dark);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.text('발음연습'))).brightness,
      Brightness.dark,
    );
    expect(await store.settings.themeMode(), ThemeMode.dark);
  });

  testWidgets('화면 테마: 저장해 둔 값으로 앱이 열린다', (tester) async {
    await store.settings.setThemeMode(ThemeMode.light);
    await store.pumpApp(tester);
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });

  testWidgets('발음연습: 영어 원고는 속도를 WPM(기본 150)으로 보여주고 따로 저장한다', (tester) async {
    await store.scripts.add(Script(
        title: 'Evening news', body: 'Good evening, everyone.', createdAt: DateTime(2026)));
    await store.settings.setPace(400);
    await store.pumpApp(tester);
    await tester.tap(find.text('발음연습'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Evening news'));
    await tester.pumpAndSettle();
    expect(find.text('WPM'), findsOneWidget);
    expect(find.text('150'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('pace-plus')));
    await tester.pumpAndSettle();
    expect(find.text('155'), findsOneWidget);
    expect(await store.settings.pace(ScriptLanguage.en), 155);
    expect(await store.settings.pace(), 400);
  });

  testWidgets('맨 위: 사람 모양 설정 아이콘, 로고 아래에 이번 주 연습 캘린더', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1100);
    addTearDown(tester.view.reset);
    final id = await store.scripts.add(Script(title: '원고', body: '가 나', createdAt: DateTime(2026)));
    await store.sessions.add(PracticeSession(
        scriptId: id,
        audioPath: 'x.wav',
        elapsed: const Duration(seconds: 5),
        syllablesPerMinute: 300,
        pitch: const [PitchPoint(t: Duration.zero, hz: 200)],
        createdAt: DateTime.now()));
    await store.pumpApp(tester);
    expect(find.byIcon(Icons.manage_accounts_outlined), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
    final week = find.byKey(const ValueKey('practice-week'));
    expect(week, findsOneWidget);
    expect(find.descendant(of: week, matching: find.text('이번 주 연습')), findsOneWidget);
    expect(find.descendant(of: week, matching: find.text('연속 1일 · 1회')), findsOneWidget);
    for (final d in ['월', '화', '수', '목', '금', '토', '일']) {
      expect(find.descendant(of: week, matching: find.text(d)), findsOneWidget);
    }
    // 누르면 월 달력(연습 기록)이 열린다.
    await tester.tap(week);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, '연습 기록'), findsOneWidget);
  });

  group('갤럭시처럼 아래에 내비게이션 바가 있을 때 (360×780, 상태 표시줄 24, 내비게이션 바 48)', () {
    void galaxy(WidgetTester tester) {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(360, 780);
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 48);
      tester.view.viewPadding = const FakeViewPadding(top: 24, bottom: 48);
      addTearDown(tester.view.reset);
    }

    testWidgets('앱 화면은 내비게이션 바 위에서 끝난다 (겹치지 않음)', (tester) async {
      galaxy(tester);
      await store.pumpApp(tester);
      expect(tester.getRect(find.byType(Navigator).first).bottom, 780 - 48);
    });

    testWidgets('메인 화면은 스크롤 없이 한 화면에 다 들어간다', (tester) async {
      galaxy(tester);
      await store.pumpApp(tester);
      expect(find.descendant(of: find.byType(HomeTab), matching: find.byType(Scrollable)), findsNothing);
      expect(tester.getRect(find.text('퍼펙트딕션')).bottom, lessThanOrEqualTo(780 - 48));
      expect(tester.getRect(find.byType(Wordmark)).top, greaterThanOrEqualTo(24));
      expect(tester.takeException(), isNull);
    });
  });
}

/// 로고 그림에 붙인 앱 이름 (글자는 그림으로 그려서 Text 위젯이 없다).
final _nameLabel = find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == 'my diction',
);

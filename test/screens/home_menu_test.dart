import 'package:announcer_app/data/models.dart';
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
    await store.pumpApp(tester);
    expect(_nameLabel, findsOneWidget);
    for (final label in ['발음연습', '원고관리', '녹음관리', '퍼펙트딕션']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.text('준비 중'), findsNothing);
    expect(find.textContaining('점수'), findsNothing);
  });

  testWidgets('맨 위 로고에 앱 이름이 들어가고, 낮은 가로 화면에서는 한 줄로 줄어든다', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await store.pumpApp(tester);
    final logo = find.byKey(const ValueKey('diction-wave'));
    expect(logo, findsOneWidget);
    expect(find.ancestor(of: logo, matching: _nameLabel), findsOneWidget);
    expect(find.text('오늘도 또렷하게, 온에어.'), findsNothing);

    tester.view.physicalSize = const Size(844, 390);
    await tester.pumpAndSettle();
    final compact = find.byKey(const ValueKey('diction-wave-compact'));
    expect(compact, findsOneWidget);
    expect(find.ancestor(of: compact, matching: _nameLabel), findsOneWidget);
    expect(tester.takeException(), isNull);
    for (final label in ['발음연습', '원고관리', '녹음관리', '퍼펙트딕션']) {
      expect(find.text(label), findsOneWidget);
    }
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

    await tester.tap(find.byTooltip('화면 테마'));
    await tester.pumpAndSettle();
    expect(find.text('기기 설정에 맞춤'), findsOneWidget);
    expect(find.text('라이트'), findsOneWidget);
    await tester.tap(find.text('다크'));
    await tester.pumpAndSettle();

    expect(app().themeMode, ThemeMode.dark);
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
}

/// 로고 그림에 붙인 앱 이름 (글자는 그림으로 그려서 Text 위젯이 없다).
final _nameLabel = find.byWidgetPredicate(
  (w) => w is Semantics && w.properties.label == 'My Diction',
);

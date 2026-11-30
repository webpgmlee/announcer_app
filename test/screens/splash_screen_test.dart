import 'package:announcer_app/screens/splash_screen.dart';
import 'package:announcer_app/theme.dart';
import 'package:announcer_app/widgets/logo.dart';
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> pump(WidgetTester tester) => tester.pumpWidget(MaterialApp(
      theme: buildTheme(),
      home: const SplashScreen(next: Scaffold(body: Text('메인 화면'))),
    ));

double opacityOfTitle(WidgetTester tester) => tester
    .widget<FadeTransition>(find
        .ancestor(of: find.text('my diction'), matching: find.byType(FadeTransition))
        .first)
    .opacity
    .value;

void main() {
  testWidgets('로고와 my diction 글자가 페이드인된다', (tester) async {
    await pump(tester);
    expect(find.text('my diction'), findsOneWidget);
    expect(find.byKey(const ValueKey('splash-icon')), findsOneWidget);
    expect(opacityOfTitle(tester), lessThan(0.1));
    await tester.pump(const Duration(milliseconds: 900));
    expect(opacityOfTitle(tester), closeTo(1, 0.01));
    expect(find.text('메인 화면'), findsNothing);
  });

  testWidgets('또렷하게 2.5초 머문다', (tester) async {
    await pump(tester);
    await tester.pump(const Duration(milliseconds: 800)); // 다 나타남
    expect(opacityOfTitle(tester), closeTo(1, 0.01));
    await tester.pump(const Duration(milliseconds: 2500)); // 0.8 + 2.5초
    expect(opacityOfTitle(tester), closeTo(1, 0.01));
    expect(find.text('메인 화면'), findsNothing);
  });

  testWidgets('머문 뒤 페이드아웃되고 메인 화면으로 넘어간다', (tester) async {
    await pump(tester);
    await tester.pump(const Duration(milliseconds: 3600));
    expect(opacityOfTitle(tester), lessThan(0.6)); // 사라지는 중
    await tester.pumpAndSettle();
    expect(find.text('my diction'), findsNothing);
    expect(find.text('메인 화면'), findsOneWidget);
  });

  testWidgets('화면을 누르면 기다리지 않고 바로 넘어간다', (tester) async {
    await pump(tester);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.byType(SplashScreen));
    await tester.pumpAndSettle();
    expect(find.text('메인 화면'), findsOneWidget);
  });

  List<double> barScales(WidgetTester tester) =>
      tester.widget<LogoMark>(find.byKey(const ValueKey('splash-icon'))).scales!;

  testWidgets('막대가 점에서 왼쪽부터 차례로 솟아오른다', (tester) async {
    await pump(tester);
    expect(barScales(tester).every((s) => s < 0.2), isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    final mid = barScales(tester);
    expect(mid.first, greaterThan(mid.last));
    await tester.pump(const Duration(milliseconds: 700)); // 1.2초: 모두 솟음
    expect(barScales(tester).every((s) => s > 0.85 && s < 1.15), isTrue);
  });

  test('전체 길이는 4초 (나타남 0.8 + 머무름 2.5 + 사라짐 0.7)', () {
    expect(splashDuration, const Duration(milliseconds: 4000));
  });

  group('폰에서 애니메이션을 꺼 둔 경우 (삼성 절전 모드·애니메이션 제거 등)', () {

    Future<void> pumpReduced(WidgetTester tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await pump(tester);
    }

    testWidgets('그래도 2.5초 넘게 보이고 바로 사라지지 않는다', (tester) async {
      await pumpReduced(tester);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('my diction'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2800)); // 3.3초
      expect(find.text('my diction'), findsOneWidget);
      expect(find.text('메인 화면'), findsNothing);
      await tester.pumpAndSettle();
      expect(find.text('메인 화면'), findsOneWidget);
    });

    testWidgets('로고 애니메이션은 그대로 보여준다 (막대가 차례로 솟아오름)', (tester) async {
      await pumpReduced(tester);
      expect(barScales(tester).every((s) => s < 0.2), isTrue);
      expect(opacityOfTitle(tester), lessThan(0.1));
      await tester.pump(const Duration(milliseconds: 500));
      final mid = barScales(tester);
      expect(mid.first, greaterThan(mid.last));
      await tester.pump(const Duration(milliseconds: 700));
      expect(barScales(tester).every((s) => s > 0.85 && s < 1.15), isTrue);
      expect(opacityOfTitle(tester), closeTo(1, 0.01));
    });
  });
}

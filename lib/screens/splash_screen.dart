// ignore: deprecated_member_use
import 'dart:math';

import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/logo.dart';

/// 시작 화면 전체 길이: 페이드인 0.8초, 또렷하게 머무름 2.5초, 페이드아웃 0.7초.
const splashDuration = Duration(milliseconds: 4000);
const _fadeIn = 800.0;
const _hold = 2500.0;
const _fadeOut = 700.0;

/// 앱을 켜면 막대 로고가 차례로 솟아오르고 "my diction"이 나타났다 사라진 뒤 [next]로 넘어간다.
/// 화면을 누르면 기다리지 않고 바로 넘어간다.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.next});
  final Widget next;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  // 폰에서 애니메이션을 꺼 두면(삼성 절전 모드·애니메이션 제거 등) Flutter는 애니메이션 시간을
  // 5%로 줄인다. 시작 화면은 "보여주는 시간"을 이 컨트롤러로 재므로, 시간은 그대로 지킨다.
  late final _c = AnimationController(
    vsync: this,
    duration: splashDuration,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final Animation<double> _opacity = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 0.0,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: _fadeIn,
    ),
    TweenSequenceItem(tween: ConstantTween(1.0), weight: _hold),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 0.0,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: _fadeOut,
    ),
  ]).animate(_c);
  late final Animation<double> _scale = Tween(begin: 0.94, end: 1.0).animate(
    CurvedAnimation(
      parent: _c,
      curve: const Interval(
        0,
        _fadeIn / (_fadeIn + _hold + _fadeOut),
        curve: Curves.easeOut,
      ),
    ),
  );
  bool _left = false;

  /// 시작 화면이 열린 뒤 지난 시간(ms).
  double get _ms => _c.value * splashDuration.inMilliseconds;

  /// 막대 높이 비율: 왼쪽부터 0.12초 간격으로 점에서 솟아오르고(살짝 튀었다 자리 잡음),
  /// 머무는 동안에는 말하는 것처럼 조금씩 오르내린다.
  List<double> _barScales() {
    final t = _ms;
    return [
      for (var i = 0; i < logoBars.length; i++)
        () {
          final rise = ((t - 150 - i * 120) / 550).clamp(0.0, 1.0);
          var scale = 0.12 + 0.88 * Curves.easeOutBack.transform(rise);
          // 1.4초부터 3.2초까지 부드럽게 들어왔다 빠지는 출렁임.
          final live = ((t - 1400) / 300).clamp(0.0, 1.0) * ((3200 - t) / 300).clamp(0.0, 1.0);
          scale *= 1 + 0.09 * live * sin(2 * pi * (t - 1400) / 650 + i * 1.3);
          return scale;
        }(),
    ];
  }

  /// "my diction" 글자는 막대보다 조금 늦게 아래에서 올라온다 (0.3~1초).
  double get _textLift =>
      16 * (1 - Curves.easeOutCubic.transform(((_ms - 300) / 700).clamp(0.0, 1.0)));

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(_goNext);
  }

  void _goNext() {
    if (_left || !mounted) return;
    _left = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 350),
        pageBuilder: (_, _, _) => widget.next,
        transitionsBuilder: (_, animation, _, child) =>
            FadeTransition(opacity: animation, child: child),
      ),
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // 애니메이션을 꺼 둔 사용자에게는 나타나고 사라지는 효과 없이 바로 또렷하게 보여준다.
    final still = MediaQuery.disableAnimationsOf(context);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _goNext,
      child: Scaffold(
        backgroundColor: context.palette.background,
        body: Center(
          child: FadeTransition(
            opacity: still ? kAlwaysCompleteAnimation : _opacity,
            child: ScaleTransition(
              scale: still ? kAlwaysCompleteAnimation : _scale,
              child: AnimatedBuilder(
                animation: _c,
                builder: (context, _) => Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    LogoMark(
                      key: const ValueKey('splash-icon'),
                      height: 110,
                      scales: still ? null : _barScales(),
                    ),
                    const SizedBox(height: 28),
                    Transform.translate(
                      offset: Offset(0, still ? 0 : _textLift),
                      child: const LogoText(fontSize: 38),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

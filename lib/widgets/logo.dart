// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme.dart';

/// 로고 막대 6개 (시안 "Bar D"): 높이 비율과 색. 세 번째 막대만 파란색, 마지막은 짧은 점.
const logoBars = [1.0, 0.75, 0.9, 0.61, 0.64, 0.21];
const logoBlueBar = 2;

/// 막대 너비와 간격 (높이 대비).
const _barWidth = 0.1;
const _barGap = 0.06;

/// 막대 로고의 가로/세로 비율.
const logoAspect = 6 * _barWidth + 5 * _barGap;

/// [rect] 안(세로 가운데 맞춤)에 막대 로고를 그린다. 앱 아이콘을 그리는 도구에서도 쓴다.
/// [scales]를 주면 막대마다 높이에 곱한다 (시작 화면 애니메이션).
void paintLogoBars(
  Canvas canvas,
  Rect rect, {
  required Color ink,
  required Color blue,
  List<double>? scales,
}) {
  final h = rect.height;
  final w = h * _barWidth;
  final gap = h * _barGap;
  final left = rect.center.dx - h * logoAspect / 2;
  for (var i = 0; i < logoBars.length; i++) {
    final bh = (h * logoBars[i] * (scales?[i] ?? 1)).clamp(w, h);
    final r = Rect.fromLTWH(left + i * (w + gap), rect.center.dy - bh / 2, w, bh);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r, Radius.circular(w / 2)),
      Paint()..color = i == logoBlueBar ? blue : ink,
    );
  }
}

/// 막대 로고. 다크 테마에서는 검은 막대가 밝은 색이 된다.
class LogoMark extends StatelessWidget {
  const LogoMark({super.key, this.height = 32, this.ink, this.blue, this.scales});
  final double height;

  /// 막대마다 높이 비율 (없으면 모두 1). 시작 화면에서 막대가 차례로 솟는 데 쓴다.
  final List<double>? scales;

  /// 막대 색 (기본: 테마 글자색), 가운데 막대 색 (기본: 테마 파랑).
  final Color? ink;
  final Color? blue;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size(height * logoAspect, height),
        painter: _LogoPainter(ink ?? context.palette.ink, blue ?? context.palette.blue, scales),
      );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.ink, this.blue, this.scales);
  final Color ink;
  final Color blue;
  final List<double>? scales;

  @override
  void paint(Canvas canvas, Size size) =>
      paintLogoBars(canvas, Offset.zero & size, ink: ink, blue: blue, scales: scales);

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.ink != ink || old.blue != blue || old.scales != scales;
}

/// 로고 글자: "my diction" (diction의 d만 파란색).
const logoText = 'my diction';

/// 막대 로고 + "my diction". [height]는 막대 높이이고 글자 크기도 여기에 맞춘다.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.height = 30});
  final double height;

  @override
  Widget build(BuildContext context) => Semantics(
        label: logoText,
        excludeSemantics: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            LogoMark(height: height),
            SizedBox(width: height * 0.5),
            LogoText(fontSize: height * 1.05),
          ],
        ),
      );
}

/// 로고 글자만: "my diction" (d만 파란색, 굵게).
class LogoText extends StatelessWidget {
  const LogoText({super.key, this.fontSize = 34});
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Text.rich(
      TextSpan(children: [
        const TextSpan(text: 'my '),
        TextSpan(text: 'd', style: TextStyle(color: p.blue)),
        const TextSpan(text: 'iction'),
      ]),
      style: TextStyle(
        fontSize: fontSize,
        height: 1,
        fontWeight: FontWeight.w700,
        letterSpacing: -fontSize * 0.025,
        color: p.ink,
      ),
    );
  }
}

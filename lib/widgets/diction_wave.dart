import 'dart:math';

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../theme.dart';

/// 메인 화면 맨 위 로고: 파란 목소리 파형 한가운데를 "My Diction" 글자 모양으로 비워 낸다.
/// [compact]이면 가로 화면용으로 낮게 그린다.
class DictionWaveBanner extends StatelessWidget {
  const DictionWaveBanner({super.key, this.compact = false});
  final bool compact;

  static const name = 'My Diction';

  @override
  Widget build(BuildContext context) => Semantics(
    label: name,
    image: true,
    child: SizedBox(
      key: ValueKey(compact ? 'diction-wave-compact' : 'diction-wave'),
      height: compact ? 72 : 168,
      width: double.infinity,
      child: CustomPaint(
        painter: DictionWavePainter(
          color: context.palette.blue,
          fontFamily: Theme.of(context).textTheme.headlineLarge?.fontFamily,
        ),
      ),
    ),
  );
}

class DictionWavePainter extends CustomPainter {
  const DictionWavePainter({
    this.color = const Color(0xFF2F6BF0),
    this.text = DictionWaveBanner.name,
    this.fontFamily,
  });

  final Color color;
  final String text;
  final String? fontFamily;

  /// 막대 사이 간격 하나의 너비(논리 픽셀). 화면 너비에 따라 막대 수가 정해진다.
  static const _slotTarget = 6.4;

  TextPainter _layoutText(double fontSize) => TextPainter(
    text: TextSpan(
      text: text,
      style: TextStyle(
        fontSize: fontSize,
        fontFamily: fontFamily,
        fontWeight: FontWeight.w900,
        letterSpacing: fontSize * 0.04,
        height: 1,
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final w = size.width;
    final h = size.height;
    final mid = h / 2;

    // 글자: 가로의 약 80%, 세로의 약 42%를 넘지 않는 크기.
    var fontSize = h * 0.42;
    var tp = _layoutText(fontSize);
    final maxTextW = w * 0.80;
    if (tp.width > maxTextW) {
      fontSize *= maxTextW / tp.width;
      tp = _layoutText(fontSize);
    }
    final textLeft = (w - tp.width) / 2;
    final textTop = mid - tp.height / 2;
    final core = Rect.fromLTRB(
      textLeft - fontSize * 0.18,
      textTop - fontSize * 0.08,
      textLeft + tp.width + fontSize * 0.18,
      textTop + tp.height + fontSize * 0.08,
    );

    final n = max(15, (w / _slotTarget).floor());
    final slot = w / n;
    final paint = Paint()..color = color;

    canvas.saveLayer(Offset.zero & size, Paint());
    for (var i = 0; i < n; i++) {
      final x = slot * (i + 0.5);
      final t = (i + 0.5) / n;
      // 양 끝은 점처럼 작고 가운데로 갈수록 커지는 말소리 모양, 막대마다 조금씩 들쭉날쭉.
      final envelope = pow(sin(pi * t), 0.55).toDouble();
      final jitter = 0.78 + 0.22 * sin(i * 1.7) * cos(i * 0.63);
      final inCore = x > core.left && x < core.right;
      var barH = h * envelope * jitter;
      if (inCore) barH = max(barH, core.height * 1.35);
      barH = barH.clamp(slot * 0.6, h);
      final spindleW = slot * 0.34;
      final top = mid - barH / 2;
      final bottom = mid + barH / 2;
      canvas.drawPath(
        Path()
          ..moveTo(x, top)
          ..quadraticBezierTo(x + spindleW, mid, x, bottom)
          ..quadraticBezierTo(x - spindleW, mid, x, top)
          ..close(),
        paint,
      );
      // 글자가 놓일 띠 안에서는 막대를 굵게 채워 글자를 비워 낼 바탕을 만든다.
      if (inCore) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset(x, mid),
              width: slot * 0.74,
              height: core.height,
            ),
            Radius.circular(slot * 0.37),
          ),
          paint,
        );
      }
    }
    // 글자 모양으로 파형을 지운다.
    canvas.saveLayer(Offset.zero & size, Paint()..blendMode = BlendMode.dstOut);
    tp.paint(canvas, Offset(textLeft, textTop));
    canvas.restore();
    canvas.restore();
  }

  @override
  bool shouldRepaint(DictionWavePainter old) =>
      old.color != color || old.text != text || old.fontFamily != fontFamily;
}

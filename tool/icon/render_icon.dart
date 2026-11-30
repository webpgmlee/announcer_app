// 앱 아이콘 PNG를 그린다. 일반 테스트에 섞이지 않게 tool/ 아래에 둔다.
// 실행: flutter test tool/icon/render_icon.dart  →  dart run flutter_launcher_icons
// 결과: assets/icon/icon.png (흰 바탕 포함), assets/icon/icon_foreground.png (적응형 아이콘 앞면)
import 'dart:io';
import 'dart:ui' as ui;

import 'package:announcer_app/theme.dart';
import 'package:announcer_app/widgets/logo.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

const _background = Color(0xFFFFFFFF);

/// 로고 시안 "Bar D": 흰 바탕 가운데에 막대 6개 (세 번째만 파랑).
/// [scale] 1.0이면 막대 높이가 캔버스의 40%, 적응형 앞면은 안전 영역에 맞게 줄인다.
void paintIcon(Canvas canvas, double size, {required bool background, double scale = 1}) {
  if (background) {
    canvas.drawRect(Offset.zero & Size(size, size), Paint()..color = _background);
  }
  final h = size * 0.40 * scale;
  paintLogoBars(
    canvas,
    Rect.fromCenter(center: Offset(size / 2, size / 2), width: h * logoAspect, height: h),
    ink: AppColors.light.ink,
    blue: AppColors.light.blue,
  );
}

Future<void> _write(String path, {required bool background, double scale = 1}) async {
  const size = 1024.0;
  final recorder = ui.PictureRecorder();
  paintIcon(Canvas(recorder), size, background: background, scale: scale);
  final image = await recorder.endRecording().toImage(size.toInt(), size.toInt());
  final png = await image.toByteData(format: ui.ImageByteFormat.png);
  File(path)
    ..createSync(recursive: true)
    ..writeAsBytesSync(png!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('render app icon', () async {
    await _write('assets/icon/icon.png', background: true);
    // 적응형 아이콘은 가장자리가 잘리므로 조금 작게 그린다.
    await _write('assets/icon/icon_foreground.png', background: false, scale: 0.8);
    expect(File('assets/icon/icon.png').lengthSync(), greaterThan(1000));
  });
}

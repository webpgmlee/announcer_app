import 'dart:io';

import 'package:announcer_app/account/privacy_policy.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/render_privacy.dart' show escapeHtml;

void main() {
  test('웹 개인정보처리방침(privacy.html)이 앱 안 방침과 같은 글이다', () {
    final html = File('web_download/privacy.html').readAsStringSync();
    expect(html, contains(escapeHtml(privacyPolicyIntro)));
    for (final s in privacyPolicySections) {
      expect(html, contains(escapeHtml(s.title)));
      for (final line in s.body.split('\n')) {
        expect(html, contains(escapeHtml(line)), reason: line);
      }
    }
  });

  test('다운로드 페이지가 방침에 링크하고, 바뀐 개인정보 문구를 쓴다', () {
    final html = File('web_download/index.html').readAsStringSync();
    expect(html, contains('href="privacy.html"'));
    expect(html, contains('음성 인식은 폰 안에서만 처리합니다.'));
    expect(html, contains('녹음 파일도 백업'));
    expect(html, isNot(contains('녹음과 결과는 폰 밖으로 보내지 않습니다.')));
  });
}

// 웹 개인정보처리방침 페이지를 앱 안 방침 글(lib/account/privacy_policy.dart)로 만든다.
// 실행: dart run tool/render_privacy.dart  →  web_download/privacy.html
// 방침 글을 고치면 다시 실행한다 (test/account/privacy_page_test.dart가 둘이 같은지 확인).
import 'dart:io';

import 'package:announcer_app/account/privacy_policy.dart';

String escapeHtml(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _body(String text) => [
      for (final line in text.split('\n'))
        line.startsWith('http')
            ? '<p><a href="${escapeHtml(line)}">${escapeHtml(line)}</a></p>'
            : '<p>${escapeHtml(line)}</p>',
    ].join('\n        ');

String renderPrivacyPage() => '''<!doctype html>
<html lang="ko">
<head>
  <meta charset="utf-8">
  <meta name="viewport" content="width=device-width, initial-scale=1">
  <title>My Diction 개인정보처리방침</title>
  <meta name="description" content="My Diction 앱의 개인정보처리방침">
  <style>
    :root { --bg: #ffffff; --card: #f7f7f5; --text: #1b1b1b; --muted: #6b6760; --line: #e2e2e2; --accent: #3b5bfd; }
    @media (prefers-color-scheme: dark) {
      :root { --bg: #141414; --card: #1e1e1d; --text: #f2f0ea; --muted: #9c988f; --line: #ffffff; --accent: #6f87ff; }
    }
    * { box-sizing: border-box; }
    body { margin: 0; background: var(--bg); color: var(--text);
      font-family: -apple-system, BlinkMacSystemFont, "Apple SD Gothic Neo", "Noto Sans KR", "Malgun Gothic", sans-serif;
      line-height: 1.7; }
    main { max-width: 640px; margin: 0 auto; padding: 40px 16px 56px; }
    h1 { font-size: 26px; margin: 0 0 12px; letter-spacing: -0.02em; }
    .lead { color: var(--muted); margin: 0 0 24px; }
    section { background: var(--card); border: 1px solid var(--line); border-radius: 20px; padding: 18px 20px; margin-bottom: 12px; }
    h2 { font-size: 17px; margin: 0 0 6px; }
    p { margin: 4px 0; overflow-wrap: anywhere; }
    a { color: var(--accent); }
    footer { color: var(--muted); font-size: 13px; text-align: center; margin-top: 28px; }
  </style>
</head>
<body>
  <main>
    <h1>My Diction 개인정보처리방침</h1>
    <p class="lead">${escapeHtml(privacyPolicyIntro)}</p>
${[
        for (final s in privacyPolicySections)
          '''    <section>
      <h2>${escapeHtml(s.title)}</h2>
        ${_body(s.body)}
    </section>''',
      ].join('\n')}
    <footer><a href="./">My Diction 다운로드</a></footer>
  </main>
</body>
</html>
''';

void main() {
  File('web_download/privacy.html').writeAsStringSync(renderPrivacyPage());
  stdout.writeln('web_download/privacy.html 만듦');
}

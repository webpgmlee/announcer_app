// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/challenge_repository.dart';
import '../data/models.dart';
import '../data/twisters.dart';
import '../providers.dart';
import '../theme.dart';

/// 설정: 내 연습 요약(마이), 화면 테마(기기 설정에 맞춤·라이트·다크), 개인정보 안내.
/// 메인 화면 오른쪽 위 설정 버튼으로 연다.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  static const _themes = [
    (ThemeMode.system, '기기 설정에 맞춤', '폰의 라이트·다크 설정을 따라요', Icons.phone_android_rounded),
    (ThemeMode.light, '라이트', '밝은 바탕', Icons.light_mode_outlined),
    (ThemeMode.dark, '다크', '어두운 바탕', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final sessions = ref.watch(allSessionsProvider).value ?? const <PracticeSession>[];
    final practiced = sessions.map((s) => s.scriptId).toSet().length;
    final best = ref.watch(challengeBestProvider).value ?? const <String, ChallengeBest>{};
    final stars = twisters.fold(0, (a, t) => a + (best[twisterKey(t.id)]?.stars ?? 0));
    final mode = ref.watch(themeModeProvider);

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 10),
          child: Text(title, style: TextStyle(color: p.muted, fontSize: 13, fontWeight: FontWeight.w600)),
        );

    Widget stat(Widget value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                DefaultTextStyle.merge(
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500),
                  child: value,
                ),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 12, color: p.muted)),
              ],
            ),
          ),
        );

    // 카드 하나에 여러 줄을 담는다 (줄 사이는 얇은 선).
    Widget group(List<Widget> rows) => Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: p.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++) ...[
                if (i > 0) Divider(height: 1, indent: 56, color: p.line),
                rows[i],
              ],
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('설정')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          section('내 연습'),
          Row(
            children: [
              stat(Text('${sessions.length}'), '녹음'),
              const SizedBox(width: 10),
              stat(Text('$practiced'), '연습한 원고'),
              const SizedBox(width: 10),
              stat(
                Text.rich(TextSpan(children: [
                  TextSpan(text: '★ ', style: TextStyle(color: p.blue)),
                  TextSpan(text: '$stars'),
                ])),
                '모은 별',
              ),
            ],
          ),
          section('화면 테마'),
          group([
            for (final (m, label, hint, icon) in _themes)
              ListTile(
                key: ValueKey('theme-${m.name}'),
                shape: const RoundedRectangleBorder(),
                leading: Icon(icon, color: p.ink),
                title: Text(label),
                subtitle: Text(hint, style: TextStyle(color: p.muted)),
                trailing: m == mode
                    ? Icon(Icons.check_circle_rounded, color: p.blue)
                    : Icon(Icons.circle_outlined, color: p.line),
                onTap: () => ref.read(themeModeProvider.notifier).set(m),
              ),
          ]),
          section('개인정보'),
          group([
            ListTile(
              shape: const RoundedRectangleBorder(),
              leading: Icon(Icons.lock_outline_rounded, color: p.ink),
              title: const Text('녹음과 음성 인식은 폰 안에서만'),
              subtitle: Text('녹음과 결과를 폰 밖으로 보내지 않아요', style: TextStyle(color: p.muted)),
            ),
          ]),
        ],
      ),
    );
  }
}

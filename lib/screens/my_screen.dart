// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/challenge_repository.dart';
import '../data/models.dart';
import '../data/twisters.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/theme_sheet.dart';

/// 마이 탭: 내 연습 기록 요약과 설정(화면 테마), 개인정보 안내.
class MyScreen extends ConsumerWidget {
  const MyScreen({super.key});

  static const _themeLabels = {
    ThemeMode.system: '기기 설정에 맞춤',
    ThemeMode.light: '라이트',
    ThemeMode.dark: '다크',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final sessions = ref.watch(allSessionsProvider).value ?? const <PracticeSession>[];
    final practiced = sessions.map((s) => s.scriptId).toSet().length;
    final best = ref.watch(challengeBestProvider).value ?? const <String, ChallengeBest>{};
    final stars = twisters.fold(0, (a, t) => a + (best[twisterKey(t.id)]?.stars ?? 0));
    final mode = ref.watch(themeModeProvider);

    Widget section(String title) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 24, 4, 8),
          child: Text(title, style: TextStyle(color: p.muted, fontSize: 13, fontWeight: FontWeight.w600)),
        );

    Widget stat(String value, String label) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                Text(value, style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w500)),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(fontSize: 12, color: p.muted)),
              ],
            ),
          ),
        );

    Widget tile({required IconData icon, required String title, String? subtitle, VoidCallback? onTap}) =>
        Material(
          color: p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
            side: BorderSide(color: p.border),
          ),
          clipBehavior: Clip.antiAlias,
          child: ListTile(
            leading: Icon(icon, color: p.ink),
            title: Text(title),
            subtitle: subtitle == null ? null : Text(subtitle, style: TextStyle(color: p.muted)),
            trailing: onTap == null ? null : Icon(Icons.chevron_right_rounded, color: p.muted),
            onTap: onTap,
          ),
        );

    return Scaffold(
      appBar: AppBar(title: const Text('마이')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          section('내 연습'),
          Row(
            children: [
              stat('${sessions.length}', '녹음'),
              const SizedBox(width: 10),
              stat('$practiced', '연습한 원고'),
              const SizedBox(width: 10),
              stat('★ $stars', '모은 별'),
            ],
          ),
          section('설정'),
          tile(
            icon: Icons.contrast_rounded,
            title: '화면 테마',
            subtitle: _themeLabels[mode],
            onTap: () => showModalBottomSheet<void>(
              context: context,
              builder: (_) => const ThemeSheet(),
            ),
          ),
          section('개인정보'),
          tile(
            icon: Icons.lock_outline_rounded,
            title: '녹음과 음성 인식은 폰 안에서만',
            subtitle: '녹음과 결과를 폰 밖으로 보내지 않아요',
          ),
        ],
      ),
    );
  }
}

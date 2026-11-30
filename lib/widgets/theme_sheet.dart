// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers.dart';
import '../theme.dart';

/// 메인 메뉴 오른쪽 위의 화면 테마 버튼.
class ThemeButton extends StatelessWidget {
  const ThemeButton({super.key});

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: '화면 테마',
    icon: Icon(Icons.contrast_rounded, color: context.palette.muted),
    onPressed: () => showModalBottomSheet<void>(
      context: context,
      builder: (_) => const ThemeSheet(),
    ),
  );
}

/// 기기 설정에 맞춤 / 라이트 / 다크 중 하나를 고르는 시트. 고르면 바로 바뀌고 저장된다.
class ThemeSheet extends ConsumerWidget {
  const ThemeSheet({super.key});

  static const _choices = [
    (
      ThemeMode.system,
      '기기 설정에 맞춤',
      '폰의 라이트·다크 설정을 따라요',
      Icons.phone_android_rounded,
    ),
    (ThemeMode.light, '라이트', '밝은 바탕', Icons.light_mode_outlined),
    (ThemeMode.dark, '다크', '어두운 바탕', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themeModeProvider);
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 0, 8, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                '화면 테마',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
            ),
            for (final (mode, label, hint, icon) in _choices)
              ListTile(
                leading: Icon(icon, color: p.ink),
                title: Text(label),
                subtitle: Text(hint, style: TextStyle(color: p.muted)),
                trailing: mode == current
                    ? Icon(Icons.check_circle_rounded, color: p.blue)
                    : null,
                selected: mode == current,
                selectedColor: p.ink,
                onTap: () => ref.read(themeModeProvider.notifier).set(mode),
              ),
          ],
        ),
      ),
    );
  }
}

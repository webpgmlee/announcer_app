// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../analysis/language.dart';
import '../theme.dart';

/// 원고 언어 칩. 누르면 한국어 / English 중에서 고른다.
/// [auto]이면 본문으로 자동으로 정한 값이라는 뜻으로 "(자동)"을 붙인다.
class LanguageChip extends StatelessWidget {
  const LanguageChip({
    super.key,
    required this.value,
    required this.onChanged,
    this.auto = false,
  });
  final ScriptLanguage value;
  final bool auto;
  final ValueChanged<ScriptLanguage> onChanged;

  @override
  Widget build(BuildContext context) => PopupMenuButton<ScriptLanguage>(
        key: const ValueKey('language-chip'),
        tooltip: '원고 언어',
        initialValue: value,
        onSelected: onChanged,
        itemBuilder: (_) => [
          for (final l in ScriptLanguage.values)
            PopupMenuItem(
              value: l,
              child: Text('${l.label} · ${l == ScriptLanguage.ko ? '음절 단위, 음절/분' : '단어 단위, WPM'}'),
            ),
        ],
        child: Chip(
          avatar: Icon(Icons.translate_rounded, size: 16, color: context.palette.ink),
          label: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(auto ? '${value.label} (자동)' : value.label),
              Icon(Icons.expand_more_rounded, size: 18, color: context.palette.muted),
            ],
          ),
          visualDensity: VisualDensity.compact,
        ),
      );
}

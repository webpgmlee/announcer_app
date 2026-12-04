// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../analysis/compare.dart';
import '../analysis/sentence.dart';

/// 상태별 배경색. 밝은 바탕·어두운 바탕 모두에서 글자를 검게 써서 읽히게 한다.
const markColors = {
  MarkStatus.misheard: Color(0xFFFFD54F), // 노랑: 다르게 들림
  MarkStatus.missing: Color(0xFFEF9A9A), // 빨강: 빠뜨림
  MarkStatus.extra: Color(0xFF90CAF9), // 파랑: 덧붙임
};

const markLabels = {
  MarkStatus.misheard: '다르게 들림',
  MarkStatus.missing: '빠뜨림',
  MarkStatus.extra: '덧붙임',
};

/// 고른 어절에 대한 설명. 맞게 읽은 어절이면 null.
String? explainMark(WordMark m) => switch (m.status) {
  MarkStatus.misheard => '이렇게 들렸어요: ${m.heardWord ?? ''}',
  MarkStatus.missing => '이 부분이 들리지 않았어요',
  MarkStatus.extra => '원고에 없는 말이 들렸어요: ${m.heardWord ?? ''}',
  MarkStatus.matched => null,
};

/// 원고 위에 비교 결과를 칠한다. 누르면 무엇이 들렸는지 알려준다.
/// [WordMark.score]가 있으면(나중의 B 기능) 어절 아래에 숫자로 함께 표시한다.
///
/// [onSelected]를 주면 고른 어절을 [selected]로 밖에서 쥐고, 설명은 밖에서 보여 준다
/// (예: 화면 아래에 고정한 [MarkSpeakPanel]).
class MarkedScript extends StatefulWidget {
  const MarkedScript({
    super.key,
    required this.marks,
    this.fontSize = 22,
    this.selected,
    this.onSelected,
  });
  final List<WordMark> marks;
  final double fontSize;
  final int? selected;
  final ValueChanged<int?>? onSelected;

  @override
  State<MarkedScript> createState() => _MarkedScriptState();
}

class _MarkedScriptState extends State<MarkedScript> {
  int? _own;

  bool get _controlled => widget.onSelected != null;
  int? get _selected => _controlled ? widget.selected : _own;

  void _tap(int i) {
    final next = _selected == i ? null : i;
    if (_controlled) {
      widget.onSelected!(next);
    } else {
      setState(() => _own = next);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sel = _selected;
    final selected = sel == null || sel >= widget.marks.length
        ? null
        : widget.marks[sel];
    final explanation = _controlled || selected == null
        ? null
        : explainMark(selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 12,
          children: [
            for (final e in markLabels.entries)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 14,
                    height: 14,
                    decoration: BoxDecoration(
                      color: markColors[e.key],
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(e.value, style: theme.textTheme.bodySmall),
                ],
              ),
          ],
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 8,
          children: [
            for (var i = 0; i < widget.marks.length; i++)
              _MarkChip(
                key: ValueKey('mark-$i'),
                mark: widget.marks[i],
                fontSize: widget.fontSize,
                selected: sel == i,
                onTap: widget.marks[i].status == MarkStatus.matched
                    ? null
                    : () => _tap(i),
              ),
          ],
        ),
        if (explanation != null) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(explanation, style: theme.textTheme.bodyLarge),
          ),
        ],
      ],
    );
  }
}

/// 화면 아래에 고정하는 듣기 영역: 고른 어절의 설명과 "단어 듣기"·"문장 듣기".
/// 원고가 길어 스크롤해도 늘 보이도록 [MarkedScript] 밖에 둔다.
class MarkSpeakPanel extends StatelessWidget {
  const MarkSpeakPanel({
    super.key,
    required this.marks,
    required this.index,
    required this.onSpeak,
    required this.onClose,
  });
  final List<WordMark> marks;
  final int index;
  final ValueChanged<String> onSpeak;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final mark = marks[index];
    final word = mark.status == MarkStatus.extra
        ? (mark.heardWord ?? '')
        : mark.scriptWord;
    return Material(
      key: const ValueKey('speak-panel'),
      color: theme.colorScheme.surfaceContainerHighest,
      elevation: 6,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      word,
                      style: theme.textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    tooltip: '닫기',
                    onPressed: onClose,
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              Text(explainMark(mark) ?? '', style: theme.textTheme.bodyLarge),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (mark.status != MarkStatus.extra)
                    FilledButton.tonalIcon(
                      key: const ValueKey('speak-word'),
                      onPressed: () => onSpeak(_plainWord(mark.scriptWord)),
                      icon: const Icon(Icons.volume_up_rounded, size: 18),
                      label: const Text('단어 듣기'),
                    ),
                  FilledButton.tonalIcon(
                    key: const ValueKey('speak-sentence'),
                    onPressed: () => onSpeak(sentenceAround(marks, index)),
                    icon: const Icon(
                      Icons.record_voice_over_outlined,
                      size: 18,
                    ),
                    label: const Text('문장 듣기'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 어절 앞뒤의 문장부호를 떼어 단어만 읽게 한다.
String _plainWord(String w) =>
    w.replaceAll(RegExp(r'^[^\p{L}\p{N}]+|[^\p{L}\p{N}]+$', unicode: true), '');

class _MarkChip extends StatelessWidget {
  const _MarkChip({
    super.key,
    required this.mark,
    required this.fontSize,
    required this.selected,
    this.onTap,
  });
  final WordMark mark;
  final double fontSize;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = markColors[mark.status];
    final isExtra = mark.status == MarkStatus.extra;
    final text = isExtra ? (mark.heardWord ?? '') : mark.scriptWord;
    final style = TextStyle(
      fontSize: fontSize,
      height: 1.4,
      color: color == null ? null : Colors.black87,
      decoration: mark.status == MarkStatus.missing
          ? TextDecoration.lineThrough
          : null,
      fontStyle: isExtra ? FontStyle.italic : null,
    );
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: BoxDecoration(
          color: color ?? Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: selected ? Border.all(width: 2) : null,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, style: style),
            if (mark.score != null)
              Text(
                '${mark.score!.round()}',
                style: Theme.of(context).textTheme.labelSmall,
              ),
          ],
        ),
      ),
    );
  }
}

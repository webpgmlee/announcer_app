// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../analysis/practice_month.dart';
import '../data/models.dart';
import '../providers.dart';
import '../theme.dart';
import '../widgets/cards.dart';
import 'result_screen.dart';

const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

/// 연습 기록: 년/월을 골라 월 달력으로 연습한 날과 월간 연습량을 본다.
/// 날짜를 누르면 그날 녹음이 아래에 나오고, 녹음을 누르면 결과 화면이 열린다.
class PracticeCalendarScreen extends ConsumerStatefulWidget {
  const PracticeCalendarScreen({super.key, this.now});

  /// 오늘 (테스트에서 고정). 없으면 지금.
  final DateTime? now;

  @override
  ConsumerState<PracticeCalendarScreen> createState() =>
      _PracticeCalendarScreenState();
}

class _PracticeCalendarScreenState
    extends ConsumerState<PracticeCalendarScreen> {
  late final DateTime _today = () {
    final n = widget.now ?? DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }();
  late int _year = _today.year;
  late int _month = _today.month;
  late DateTime? _selected = _today;

  void _show(YearMonth ym) => setState(() {
    _year = ym.year;
    _month = ym.month;
    // 오늘이 있는 달이면 오늘을, 아니면 아무 날도 고르지 않는다.
    _selected = (_today.year == ym.year && _today.month == ym.month)
        ? _today
        : null;
  });

  Future<void> _pickMonth() async {
    final picked = await showModalBottomSheet<YearMonth>(
      context: context,
      builder: (_) => _MonthPicker(year: _year, month: _month),
    );
    if (picked != null) _show(picked);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sessions =
        ref.watch(allSessionsProvider).value ?? const <PracticeSession>[];
    final scripts = {
      for (final s in ref.watch(scriptsProvider).value ?? const <Script>[])
        s.id: s,
    };
    final month = practiceMonth(
      [for (final s in sessions) s.createdAt],
      _year,
      _month,
    );
    final selected = _selected;
    final daySessions =
        selected == null
              ? <PracticeSession>[]
              : [
                  for (final s in sessions)
                    if (s.createdAt.year == selected.year &&
                        s.createdAt.month == selected.month &&
                        s.createdAt.day == selected.day &&
                        scripts.containsKey(s.scriptId))
                      s,
                ]
          ..sort((a, b) => a.createdAt.compareTo(b.createdAt));

    Widget stat(String key, String value, String label) => Expanded(
      child: Container(
        key: ValueKey(key),
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: p.border),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 2),
            Text(label, style: TextStyle(fontSize: 12, color: p.muted)),
          ],
        ),
      ),
    );

    return Scaffold(
      appBar: AppBar(title: const Text('연습 기록')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        children: [
          Row(
            children: [
              IconButton(
                tooltip: '이전 달',
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => _show(previousMonth(_year, _month)),
              ),
              Expanded(
                child: Center(
                  child: TextButton(
                    key: const ValueKey('month-picker'),
                    onPressed: _pickMonth,
                    style: TextButton.styleFrom(foregroundColor: p.ink),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_year년 $_month월',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 2),
                        Icon(Icons.expand_more_rounded, color: p.muted),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: '다음 달',
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => _show(nextMonth(_year, _month)),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              stat('stat-total', '${month.total}회', '녹음'),
              const SizedBox(width: 10),
              stat('stat-days', '${month.practicedDays}일', '연습한 날'),
              const SizedBox(width: 10),
              stat('stat-streak', '${month.longestStreak}일', '가장 긴 연속'),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.fromLTRB(8, 14, 8, 10),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: p.border),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    for (final d in _weekdays)
                      Expanded(
                        child: Center(
                          child: Text(
                            d,
                            style: TextStyle(fontSize: 12, color: p.muted),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                _MonthGrid(
                  cells: monthCells(_year, _month),
                  counts: month.countByDay,
                  today: _today,
                  selected: selected,
                  onTap: (d) => setState(() => _selected = d),
                ),
                const SizedBox(height: 6),
                _Legend(),
              ],
            ),
          ),
          const SizedBox(height: 18),
          if (selected != null) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
              child: Text(
                '${selected.month}월 ${selected.day}일 (${_weekdays[selected.weekday - 1]}) · ${daySessions.length}회',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (daySessions.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Text('이날은 연습하지 않았어요', style: TextStyle(color: p.muted)),
              )
            else
              for (final s in daySessions)
                ListCard(
                  margin: const EdgeInsets.only(bottom: 10),
                  icon: Icons.graphic_eq_rounded,
                  title: scripts[s.scriptId]!.title,
                  subtitle:
                      '${s.createdAt.hour.toString().padLeft(2, '0')}:'
                      '${s.createdAt.minute.toString().padLeft(2, '0')} · '
                      '${formatDuration(s.elapsed)} · '
                      '${scripts[s.scriptId]!.lang.formatPace(s.syllablesPerMinute)}',
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => ResultScreen(
                        script: scripts[s.scriptId]!,
                        session: s,
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    );
  }
}

/// 날짜 칸들. 연습한 날은 녹음 횟수만큼 진한 파랑(1회 옅게, 2회 중간, 3회 이상 진하게).
class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    required this.cells,
    required this.counts,
    required this.today,
    required this.selected,
    required this.onTap,
  });
  final List<DateTime?> cells;
  final Map<int, int> counts;
  final DateTime today;
  final DateTime? selected;
  final ValueChanged<DateTime> onTap;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      for (var r = 0; r < cells.length ~/ 7; r++)
        Row(
          children: [
            for (var c = 0; c < 7; c++)
              Expanded(child: _cell(context, cells[r * 7 + c])),
          ],
        ),
    ],
  );

  Widget _cell(BuildContext context, DateTime? day) {
    if (day == null) return const SizedBox(height: 46);
    final p = context.palette;
    final count = counts[day.day] ?? 0;
    final isToday = day == today;
    final isSelected = day == selected;
    final future = day.isAfter(today);
    final fill = count == 0 ? Colors.transparent : _shade(p, count);
    final text = count >= 2
        ? Colors.white
        : count == 1
        ? p.ink
        : future
        ? p.unfilled
        : p.ink;
    final key =
        'day-${day.year}-${day.month.toString().padLeft(2, '0')}-${day.day.toString().padLeft(2, '0')}';
    return InkResponse(
      key: ValueKey(key),
      onTap: () => onTap(day),
      radius: 22,
      child: SizedBox(
        height: 46,
        child: Center(
          child: Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: fill,
              border: isSelected
                  ? Border.all(color: p.ink, width: 2)
                  : isToday
                  ? Border.all(color: p.blue, width: 2)
                  : null,
            ),
            alignment: Alignment.center,
            child: Text(
              '${day.day}',
              style: TextStyle(
                fontSize: 13,
                color: isToday && count == 0 ? p.blue : text,
                fontWeight: isToday || isSelected
                    ? FontWeight.w700
                    : FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }

  static Color _shade(AppColors p, int count) => switch (count) {
    1 => p.blue.withValues(alpha: 0.25),
    2 => p.blue.withValues(alpha: 0.6),
    _ => AppColors.light.blue,
  };
}

/// 진하기 안내: 1회 · 2회 · 3회 이상.
class _Legend extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    Widget dot(Color c, String label) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 12,
          height: 12,
          decoration: BoxDecoration(color: c, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: TextStyle(fontSize: 11, color: p.muted)),
      ],
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        dot(_MonthGrid._shade(p, 1), '1회'),
        const SizedBox(width: 10),
        dot(_MonthGrid._shade(p, 2), '2회'),
        const SizedBox(width: 10),
        dot(_MonthGrid._shade(p, 3), '3회 이상'),
        const SizedBox(width: 8),
      ],
    );
  }
}

/// 년/월 고르기: 위에서 해를 넘기고, 열두 달 중 하나를 누른다.
class _MonthPicker extends StatefulWidget {
  const _MonthPicker({required this.year, required this.month});
  final int year;
  final int month;

  @override
  State<_MonthPicker> createState() => _MonthPickerState();
}

class _MonthPickerState extends State<_MonthPicker> {
  late int _year = widget.year;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: '이전 해',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: () => setState(() => _year--),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      '$_year년',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: '다음 해',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: () => setState(() => _year++),
                ),
              ],
            ),
            const SizedBox(height: 8),
            GridView.count(
              crossAxisCount: 4,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.8,
              children: [
                for (var m = 1; m <= 12; m++)
                  Material(
                    color: _year == widget.year && m == widget.month
                        ? AppColors.light.blue
                        : p.surface,
                    shape: StadiumBorder(side: BorderSide(color: p.border)),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () =>
                          Navigator.pop(context, (year: _year, month: m)),
                      child: Center(
                        child: Text(
                          '$m월',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: _year == widget.year && m == widget.month
                                ? Colors.white
                                : p.ink,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../analysis/practice_week.dart';
import '../theme.dart';

/// 메인 화면 한 줄 캘린더 (월~일). 연습한 날은 파란 동그라미, 오늘은 테두리, 아직 오지 않은 날은 흐리게.
class PracticeWeekStrip extends StatelessWidget {
  const PracticeWeekStrip({super.key, required this.week, this.onTap});
  final PracticeWeek week;
  final VoidCallback? onTap;

  static const _weekdays = ['월', '화', '수', '목', '금', '토', '일'];

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      key: const ValueKey('practice-week'),
      color: p.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(color: p.line),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Column(
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '이번 주 연습',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    '연속 ${week.streak}일 · ${week.count}회',
                    style: TextStyle(
                      fontSize: 13,
                      color: p.blue,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (var i = 0; i < 7; i++) Expanded(child: _day(context, i)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _day(BuildContext context, int i) {
    final p = context.palette;
    final done = week.practiced[i];
    final today = i == week.todayIndex;
    final future = i > week.todayIndex;
    final number = week.days[i].day;

    final Color fill = done ? AppColors.light.blue : Colors.transparent;
    final Color text = done
        ? Colors.white
        : today
        ? p.blue
        : future
        ? p.unfilled
        : p.ink;
    return Column(
      children: [
        Text(_weekdays[i], style: TextStyle(fontSize: 11, color: p.muted)),
        const SizedBox(height: 6),
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: fill,
            // 오늘은 테두리로 표시한다 (연습했으면 동그라미 바깥에 한 겹 더).
            border: today
                ? Border.all(
                    color: done ? p.blue.withValues(alpha: 0.35) : p.blue,
                    width: 2,
                  )
                : null,
          ),
          alignment: Alignment.center,
          child: Text(
            '$number',
            style: TextStyle(
              fontSize: 13,
              color: text,
              fontWeight: today ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

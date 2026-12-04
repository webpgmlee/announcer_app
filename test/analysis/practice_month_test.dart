import 'package:announcer_app/analysis/practice_month.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('달력 칸: 월요일 시작, 1일 앞은 빈칸, 7의 배수 칸', () {
    // 2026년 12월 1일은 화요일, 31일까지.
    final cells = monthCells(2026, 12);
    expect(cells.length % 7, 0);
    expect(cells.first, isNull);
    expect(cells[1], DateTime(2026, 12, 1));
    expect(cells.whereType<DateTime>().length, 31);
    expect(cells.whereType<DateTime>().last, DateTime(2026, 12, 31));
  });

  test('2월 (윤년 아님), 1일이 월요일이면 빈칸 없이 시작', () {
    // 2027년 2월 1일은 월요일, 28일까지.
    final cells = monthCells(2027, 2);
    expect(cells.first, DateTime(2027, 2, 1));
    expect(cells.whereType<DateTime>().length, 28);
    expect(cells.length, 28);
  });

  test('월간 연습량: 날짜별 횟수, 녹음 수, 연습한 날, 그 달 가장 긴 연속', () {
    final m = practiceMonth(
      [
        DateTime(2026, 11, 30, 23), // 지난달
        DateTime(2026, 12, 1, 9),
        DateTime(2026, 12, 1, 21),
        DateTime(2026, 12, 2, 8),
        DateTime(2026, 12, 3, 8),
        DateTime(2026, 12, 10, 8),
        DateTime(2027, 1, 1, 8), // 다음 달
      ],
      2026,
      12,
    );
    expect(m.countByDay[1], 2);
    expect(m.countByDay[2], 1);
    expect(m.countByDay[4], isNull);
    expect(m.total, 5);
    expect(m.practicedDays, 4);
    expect(m.longestStreak, 3);
  });

  test('기록이 없는 달은 모두 0', () {
    final m = practiceMonth(const [], 2026, 12);
    expect(m.total, 0);
    expect(m.practicedDays, 0);
    expect(m.longestStreak, 0);
  });

  test('이전 달 / 다음 달 (해가 바뀜)', () {
    expect(previousMonth(2026, 1), (year: 2025, month: 12));
    expect(nextMonth(2026, 12), (year: 2027, month: 1));
    expect(nextMonth(2026, 5), (year: 2026, month: 6));
  });
}

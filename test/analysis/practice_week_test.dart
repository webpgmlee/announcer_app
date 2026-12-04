import 'package:announcer_app/analysis/practice_week.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // 2026-12-04는 금요일.
  final friday = DateTime(2026, 12, 4, 15, 30);

  test('이번 주는 월요일부터 일요일까지 7일', () {
    final w = practiceWeek(const [], friday);
    expect(w.days.first, DateTime(2026, 11, 30));
    expect(w.days.last, DateTime(2026, 12, 6));
    expect(w.days.length, 7);
    expect(w.todayIndex, 4);
  });

  test('연습한 날 표시와 이번 주 횟수 (지난주 기록은 빼고)', () {
    final w = practiceWeek([
      DateTime(2026, 11, 30, 9),
      DateTime(2026, 12, 2, 21),
      DateTime(2026, 12, 2, 22),
      DateTime(2026, 12, 4, 8),
      DateTime(2026, 11, 29, 23), // 지난주 일요일
    ], friday);
    expect(w.practiced, [true, false, true, false, true, false, false]);
    expect(w.count, 4);
  });

  test('연속 일수: 오늘부터 거꾸로 이어진 날 (주를 넘어서도 센다)', () {
    final w = practiceWeek([
      DateTime(2026, 11, 28),
      DateTime(2026, 11, 29),
      DateTime(2026, 11, 30),
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 3),
      DateTime(2026, 12, 4),
    ], friday);
    expect(w.streak, 2);
  });

  test('오늘 아직 안 했으면 어제까지 이어진 날을 센다', () {
    final w = practiceWeek([
      DateTime(2026, 12, 2),
      DateTime(2026, 12, 3),
    ], friday);
    expect(w.streak, 2);
  });

  test('어제도 오늘도 안 했으면 연속 0일', () {
    expect(practiceWeek([DateTime(2026, 12, 2)], friday).streak, 0);
  });

  test('일요일이면 그 주의 마지막 칸이 오늘', () {
    final w = practiceWeek(const [], DateTime(2026, 12, 6, 23));
    expect(w.days.first, DateTime(2026, 11, 30));
    expect(w.todayIndex, 6);
  });
}

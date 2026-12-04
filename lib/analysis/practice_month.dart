/// 연습 기록 화면의 월 달력: 칸 배치와 그 달의 연습량.
library;

typedef YearMonth = ({int year, int month});

YearMonth previousMonth(int year, int month) =>
    month == 1 ? (year: year - 1, month: 12) : (year: year, month: month - 1);

YearMonth nextMonth(int year, int month) =>
    month == 12 ? (year: year + 1, month: 1) : (year: year, month: month + 1);

int daysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

/// 월요일부터 시작하는 달력 칸. 1일 앞과 말일 뒤는 null로 채워 7의 배수로 맞춘다.
List<DateTime?> monthCells(int year, int month) {
  final lead = DateTime(year, month, 1).weekday - DateTime.monday;
  final days = daysInMonth(year, month);
  final cells = <DateTime?>[
    for (var i = 0; i < lead; i++) null,
    for (var d = 1; d <= days; d++) DateTime(year, month, d),
  ];
  while (cells.length % 7 != 0) {
    cells.add(null);
  }
  return cells;
}

class PracticeMonth {
  const PracticeMonth({
    required this.countByDay,
    required this.total,
    required this.practicedDays,
    required this.longestStreak,
  });

  /// 날짜(1~31) → 그날 녹음 횟수. 연습하지 않은 날은 없다.
  final Map<int, int> countByDay;

  /// 그 달 녹음 횟수.
  final int total;

  /// 그 달 연습한 날 수.
  final int practicedDays;

  /// 그 달 안에서 하루도 빠짐없이 이어진 가장 긴 날 수.
  final int longestStreak;
}

PracticeMonth practiceMonth(
  Iterable<DateTime> sessionTimes,
  int year,
  int month,
) {
  final counts = <int, int>{};
  for (final t in sessionTimes) {
    if (t.year == year && t.month == month)
      counts[t.day] = (counts[t.day] ?? 0) + 1;
  }
  var longest = 0, run = 0;
  for (var d = 1; d <= daysInMonth(year, month); d++) {
    run = counts.containsKey(d) ? run + 1 : 0;
    if (run > longest) longest = run;
  }
  return PracticeMonth(
    countByDay: counts,
    total: counts.values.fold(0, (a, b) => a + b),
    practicedDays: counts.length,
    longestStreak: longest,
  );
}

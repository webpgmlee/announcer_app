/// 메인 화면 한 줄 캘린더: 이번 주(월~일) 연습한 날, 이번 주 녹음 횟수, 연속 연습 일수.
class PracticeWeek {
  const PracticeWeek({
    required this.days,
    required this.practiced,
    required this.todayIndex,
    required this.count,
    required this.streak,
  });

  /// 이번 주 월요일부터 일요일까지 (자정 기준 날짜).
  final List<DateTime> days;

  /// [days]의 날마다 연습했는지.
  final List<bool> practiced;

  /// 오늘이 [days]의 몇 번째인지 (0 = 월요일).
  final int todayIndex;

  /// 이번 주 녹음 횟수.
  final int count;

  /// 오늘(오늘 아직 안 했으면 어제)부터 거꾸로 하루도 빠짐없이 연습한 날 수. 주를 넘어서도 센다.
  final int streak;
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

PracticeWeek practiceWeek(Iterable<DateTime> sessionTimes, DateTime now) {
  final today = _day(now);
  final monday = DateTime(
    today.year,
    today.month,
    today.day - (today.weekday - DateTime.monday),
  );
  final days = [
    for (var i = 0; i < 7; i++)
      DateTime(monday.year, monday.month, monday.day + i),
  ];
  final practicedDays = {for (final t in sessionTimes) _day(t)};

  var count = 0;
  for (final t in sessionTimes) {
    final d = _day(t);
    if (!d.isBefore(days.first) && !d.isAfter(days.last)) count++;
  }

  var streak = 0;
  var d = practicedDays.contains(today)
      ? today
      : DateTime(today.year, today.month, today.day - 1);
  while (practicedDays.contains(d)) {
    streak++;
    d = DateTime(d.year, d.month, d.day - 1);
  }

  return PracticeWeek(
    days: days,
    practiced: [for (final day in days) practicedDays.contains(day)],
    todayIndex: today.weekday - DateTime.monday,
    count: count,
    streak: streak,
  );
}

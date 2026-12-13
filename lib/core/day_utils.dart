/// 'yyyy-mm-dd' for a local date, the same format the database uses.
String dayKey(DateTime date) {
  final month = date.month.toString().padLeft(2, '0');
  final day = date.day.toString().padLeft(2, '0');
  return '${date.year.toString().padLeft(4, '0')}-$month-$day';
}

/// Consecutive days with activity, counting back from today. The streak stays
/// alive through today until the day ends, so it only breaks after a full day
/// with nothing.
int streakFrom(Map<String, int> activityByDay) {
  var day = DateTime.now();
  if (!activityByDay.containsKey(dayKey(day))) {
    day = DateTime(day.year, day.month, day.day - 1);
  }

  var streak = 0;
  while (activityByDay.containsKey(dayKey(day))) {
    streak++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return streak;
}
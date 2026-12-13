import 'package:flutter/foundation.dart';

import '../data/app_database.dart';

/// Daily activity: today's count toward the goal and the learning streak.
class ActivityProvider extends ChangeNotifier {
  ActivityProvider({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  /// Learning activities needed each day to reach the daily goal.
  static const int dailyGoal = 5;

  final AppDatabase _database;
  Map<String, int> _byDay = {};

  int get todayCount => _byDay[_key(DateTime.now())] ?? 0;

  /// Consecutive days with activity. A streak stays alive through today
  /// until the day ends, so it only breaks after a full day with nothing.
  int get streakDays {
    var day = DateTime.now();
    if (!_byDay.containsKey(_key(day))) {
      day = DateTime(day.year, day.month, day.day - 1);
    }

    var streak = 0;
    while (_byDay.containsKey(_key(day))) {
      streak++;
      day = DateTime(day.year, day.month, day.day - 1);
    }
    return streak;
  }

  static String _key(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year.toString().padLeft(4, '0')}-$month-$day';
  }

  Future<void> load() async {
    try {
      _byDay = await _database.getActivityByDay();
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load activity: $error');
    }
  }
}
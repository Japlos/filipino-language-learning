import 'package:flutter/foundation.dart';

import '../data/app_database.dart';
import '../models/quiz_result.dart';

/// Quiz history and the numbers calculated from it.
class ProgressProvider extends ChangeNotifier {
  ProgressProvider({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  List<QuizResult> _results = [];

  /// Newest first.
  List<QuizResult> get results => _results;

  int get quizzesTaken => _results.length;

  int get _totalQuestions =>
      _results.fold<int>(0, (sum, result) => sum + result.total);

  int get _totalCorrect =>
      _results.fold<int>(0, (sum, result) => sum + result.correct);

  /// Correct answers across all quizzes, as a percentage.
  int get accuracyPercent => _totalQuestions == 0
      ? 0
      : (_totalCorrect * 100 / _totalQuestions).round();

  int get bestPercent => _results.fold<int>(
        0,
        (best, result) => result.percent > best ? result.percent : best,
      );

  Future<void> load() async {
    try {
      _results = await _database.getQuizResults();
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to load quiz history: $error');
    }
  }

  Future<void> saveQuizResult({
    required String level,
    required int total,
    required int correct,
    required List<String> missedWordIds,
  }) async {
    try {
      await _database.saveQuizResult(
        level: level,
        total: total,
        correct: correct,
        missedWordIds: missedWordIds,
      );
      await load();
    } catch (error) { 
      debugPrint('Failed to save quiz result: $error');
    }
  }
}
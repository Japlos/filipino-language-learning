/// One finished quiz, as saved in the database.
class QuizResult {
  const QuizResult({
    required this.id,
    required this.level,
    required this.total,
    required this.correct,
    required this.missedWordIds,
    required this.takenAt,
  });

  final int id;

  /// Not used any more. Quizzes no longer have levels.
  final String level;
  final int total;
  final int correct;
  final List<String> missedWordIds;
  final DateTime takenAt;

  int get percent => total == 0 ? 0 : (correct * 100 / total).round();

  /// Shown as "`<this>` quiz", for example "25-question quiz".
  String get levelLabel => '$total-question';
}
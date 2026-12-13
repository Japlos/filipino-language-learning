import 'package:flutter/material.dart';

/// XP values for each kind of learning activity.
class XpRules {
  XpRules._();

  static const int lessonCompleted = 10;
  static const int wordLearned = 5;
  static const int wordReviewed = 1;
  static const int quizPerCorrect = 1;
  static const int quizPerfectBonus = 10;
  static const int dailyGoal = 15;
  static const int dailyChallenge = 20;
}

/// Levels unlock as the student earns XP.
class LevelInfo {
  LevelInfo._();

  static const List<String> titles = [
    'Baguhan',
    'Nag-aaral',
    'Masipag',
    'Mahusay',
    'Dalubhasa',
    'Pantas',
  ];

  static const List<String> meanings = [
    'Beginner',
    'Learner',
    'Hardworking',
    'Skilled',
    'Expert',
    'Wise',
  ];

  /// Total XP needed to reach this level. Level 1 needs 0.
  static int xpForLevel(int level) => 20 * (level - 1) * level;

  static int levelForXp(int xp) {
    var level = 1;
    while (xp >= xpForLevel(level + 1)) {
      level++;
    }
    return level;
  }

  static String titleFor(int level) => titles[_index(level)];
  static String meaningFor(int level) => meanings[_index(level)];

  static int _index(int level) {
    final index = level - 1;
    return index >= titles.length ? titles.length - 1 : index;
  }
}

/// The numbers badges are checked against.
class LearningStats {
  const LearningStats({
    required this.lessonsCompleted,
    required this.wordsLearned,
    required this.quizzesTaken,
    required this.perfectQuizzes,
    required this.goalDays,
    required this.challengesDone,
    required this.streakDays,
    required this.level,
    required this.totalWords,
  });

  final int lessonsCompleted;
  final int wordsLearned;
  final int quizzesTaken;
  final int perfectQuizzes;
  final int goalDays;
  final int challengesDone;
  final int streakDays;
  final int level;
  final int totalWords;
}

class BadgeDef {
  BadgeDef({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.isEarned,
  });

  final String id;
  final String title;
  final String description;
  final IconData icon;
  final bool Function(LearningStats stats) isEarned;
}

final List<BadgeDef> allBadges = [
  BadgeDef(
    id: 'first_lesson',
    title: 'First Lesson',
    description: 'Complete your first lesson.',
    icon: Icons.flag_rounded,
    isEarned: (s) => s.lessonsCompleted >= 1,
  ),
  BadgeDef(
    id: 'ten_lessons',
    title: 'Ten Lessons',
    description: 'Complete 10 lessons.',
    icon: Icons.menu_book_rounded,
    isEarned: (s) => s.lessonsCompleted >= 10,
  ),
  BadgeDef(
    id: 'lesson_master',
    title: 'Lesson Master',
    description: 'Complete 25 lessons.',
    icon: Icons.workspace_premium_rounded,
    isEarned: (s) => s.lessonsCompleted >= 25,
  ),
  BadgeDef(
    id: 'word_collector',
    title: 'Word Collector',
    description: 'Learn 10 words with flashcards.',
    icon: Icons.style_rounded,
    isEarned: (s) => s.wordsLearned >= 10,
  ),
  BadgeDef(
    id: 'vocab_builder',
    title: 'Vocabulary Builder',
    description: 'Learn 30 words with flashcards.',
    icon: Icons.library_books_rounded,
    isEarned: (s) => s.wordsLearned >= 30,
  ),
  BadgeDef(
    id: 'word_master',
    title: 'Word Master',
    description: 'Learn every word.',
    icon: Icons.emoji_events_rounded,
    isEarned: (s) => s.totalWords > 0 && s.wordsLearned >= s.totalWords,
  ),
  BadgeDef(
    id: 'first_quiz',
    title: 'First Quiz',
    description: 'Finish your first quiz.',
    icon: Icons.quiz_rounded,
    isEarned: (s) => s.quizzesTaken >= 1,
  ),
  BadgeDef(
    id: 'perfect_score',
    title: 'Perfect Score',
    description: 'Get every answer right in a quiz.',
    icon: Icons.stars_rounded,
    isEarned: (s) => s.perfectQuizzes >= 1,
  ),
  BadgeDef(
    id: 'quiz_regular',
    title: 'Quiz Regular',
    description: 'Finish 5 quizzes.',
    icon: Icons.fact_check_rounded,
    isEarned: (s) => s.quizzesTaken >= 5,
  ),
  BadgeDef(
    id: 'streak_3',
    title: '3-Day Streak',
    description: 'Learn 3 days in a row.',
    icon: Icons.local_fire_department_rounded,
    isEarned: (s) => s.streakDays >= 3,
  ),
  BadgeDef(
    id: 'streak_7',
    title: '7-Day Streak',
    description: 'Learn 7 days in a row.',
    icon: Icons.whatshot_rounded,
    isEarned: (s) => s.streakDays >= 7,
  ),
  BadgeDef(
    id: 'daily_goal',
    title: 'Daily Goal',
    description: 'Reach your daily goal.',
    icon: Icons.track_changes_rounded,
    isEarned: (s) => s.goalDays >= 1,
  ),
  BadgeDef(
    id: 'challenger',
    title: 'Challenger',
    description: 'Complete a daily challenge.',
    icon: Icons.bolt_rounded,
    isEarned: (s) => s.challengesDone >= 1,
  ),
  BadgeDef(
    id: 'rising_star',
    title: 'Rising Star',
    description: 'Reach level 5.',
    icon: Icons.auto_awesome_rounded,
    isEarned: (s) => s.level >= 5,
  ),
];

enum ChallengeKind { lessons, known, quizzes, quizScore, flashcards }

class ChallengeDef {
  const ChallengeDef({
    required this.id,
    required this.kind,
    required this.title,
    required this.description,
    required this.target,
    required this.icon,
  });

  final String id;
  final ChallengeKind kind;
  final String title;
  final String description;
  final int target;
  final IconData icon;
}

const List<ChallengeDef> allChallenges = [
  ChallengeDef(
    id: 'lessons_2',
    kind: ChallengeKind.lessons,
    title: 'Complete 2 lessons',
    description: 'Finish two vocabulary lessons today.',
    target: 2,
    icon: Icons.menu_book_rounded,
  ),
  ChallengeDef(
    id: 'known_3',
    kind: ChallengeKind.known,
    title: 'Learn 3 new words',
    description: 'Mark three new words as Know It in Flashcards.',
    target: 3,
    icon: Icons.style_rounded,
  ),
  ChallengeDef(
    id: 'quiz_1',
    kind: ChallengeKind.quizzes,
    title: 'Finish a quiz',
    description: 'Complete any quiz today.',
    target: 1,
    icon: Icons.quiz_rounded,
  ),
  ChallengeDef(
    id: 'quiz_80',
    kind: ChallengeKind.quizScore,
    title: 'Score 80% or higher',
    description: 'Get 80% or more in a quiz today.',
    target: 1,
    icon: Icons.track_changes_rounded,
  ),
  ChallengeDef(
    id: 'flash_10',
    kind: ChallengeKind.flashcards,
    title: 'Practice 10 flashcards',
    description: 'Mark ten flashcards today.',
    target: 10,
    icon: Icons.flip_rounded,
  ),
];

ChallengeDef? challengeById(String id) {
  for (final challenge in allChallenges) {
    if (challenge.id == id) return challenge;
  }
  return null;
}

class ChallengeProgress {
  const ChallengeProgress(this.def, this.current);

  final ChallengeDef def;
  final int current;

  bool get done => current >= def.target;
  int get shown => current > def.target ? def.target : current;
  double get fraction => shown / def.target;
}

/// What the student just earned, shown as a short celebration.
class Reward {
  const Reward({
    required this.xp,
    this.newLevel,
    this.badges = const [],
    this.challengeTitle,
  });

  final int xp;
  final int? newLevel;
  final List<BadgeDef> badges;
  final String? challengeTitle;

  Reward merge(Reward other) => Reward(
        xp: xp + other.xp,
        newLevel: other.newLevel ?? newLevel,
        badges: [...badges, ...other.badges],
        challengeTitle: other.challengeTitle ?? challengeTitle,
      );
}
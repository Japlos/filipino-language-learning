import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../models/gamification.dart';
import '../models/quiz_result.dart';
import '../models/custom_card.dart';

/// Word progress values used by flashcards and lessons.
class WordStatus {
  WordStatus._();
  static const String known = 'known';
  static const String review = 'review';
}

/// Counts used for badges and daily challenges.
class LearningCounts {
  const LearningCounts({
    required this.lessonsCompleted,
    required this.wordsLearned,
    required this.quizzesTaken,
    required this.perfectQuizzes,
    required this.goalDays,
    required this.challengesDone,
    required this.todayLessons,
    required this.todayKnown,
    required this.todayQuizzes,
    required this.todayFlashcards,
    required this.todayBestQuizPercent,
  });

  final int lessonsCompleted;
  final int wordsLearned;
  final int quizzesTaken;
  final int perfectQuizzes;
  final int goalDays;
  final int challengesDone;
  final int todayLessons;
  final int todayKnown;
  final int todayQuizzes;
  final int todayFlashcards;
  final int todayBestQuizPercent;
}

/// Local SQLite storage for the student's own data (favorites, progress,
/// lesson completion, quiz results, unfinished quiz, activity, XP and
/// badges). Lesson content stays in the JSON files.
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  static const int _version = 7;

  Database? _db;

  Future<Database> get database async {
    final existing = _db;
    if (existing != null) return existing;

    final folder = await getDatabasesPath();
    final db = await openDatabase(
      p.join(folder, 'filipino_app.db'),
      version: _version,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
    _db = db;
    return db;
  }

    Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE favorites (
        word_id TEXT PRIMARY KEY,
        created_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE word_progress (
        word_id TEXT PRIMARY KEY,
        status TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
    await _createQuizTables(db);
    await _createLessonTables(db);
    await _createActivityTable(db);
    await _createQuizSessionTable(db);
    await _createGamificationTables(db);
    await _createCustomCardsTable(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await _createQuizTables(db);
    }
    if (oldVersion < 3) {
      await _createLessonTables(db);
    }
    if (oldVersion < 4) {
      await _createActivityTable(db);
      await _backfillActivity(db);
    }
    if (oldVersion < 5) {
      await _createQuizSessionTable(db);
    }
    if (oldVersion < 6) {
      await _createGamificationTables(db);
      // Give XP for everything the student already did.
      await _syncXp(db, dailyGoal: 5);
    }
    if (oldVersion < 7) {
      await _createCustomCardsTable(db);
    }
  }

  Future<void> _createQuizTables(Database db) async {
    await db.execute('''
      CREATE TABLE quiz_results (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        level TEXT NOT NULL,
        total INTEGER NOT NULL,
        correct INTEGER NOT NULL,
        missed_word_ids TEXT NOT NULL,
        taken_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _createLessonTables(Database db) async {
    await db.execute('''
      CREATE TABLE lesson_progress (
        word_id TEXT PRIMARY KEY,
        studied_at INTEGER NOT NULL,
        completed_at INTEGER
      )
    ''');
  }

  Future<void> _createActivityTable(Database db) async {
    await db.execute('''
      CREATE TABLE activity_log (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        kind TEXT NOT NULL,
        at INTEGER NOT NULL
      )
    ''');
  }

  /// One row at most (id = 1): the quiz the student has not finished yet.
  Future<void> _createQuizSessionTable(Database db) async {
    await db.execute('''
      CREATE TABLE quiz_session (
        id INTEGER PRIMARY KEY,
        level TEXT NOT NULL,
        questions TEXT NOT NULL,
        total INTEGER NOT NULL,
        question_index INTEGER NOT NULL,
        score INTEGER NOT NULL,
        missed_word_ids TEXT NOT NULL,
        selected INTEGER,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  /// XP events (each earned once, by its unique key), unlocked badges, and
  /// the daily challenge chosen for each day.
  Future<void> _createGamificationTables(Database db) async {
    await db.execute('''
      CREATE TABLE xp_events (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        event_key TEXT NOT NULL UNIQUE,
        kind TEXT NOT NULL,
        xp INTEGER NOT NULL,
        at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE badges (
        badge_id TEXT PRIMARY KEY,
        unlocked_at INTEGER NOT NULL
      )
    ''');
    await db.execute('''
      CREATE TABLE daily_challenge (
        day TEXT PRIMARY KEY,
        challenge_id TEXT NOT NULL
      )
    ''');
  }

  /// Copies activity the student already did before the log existed.
  Future<void> _backfillActivity(Database db) async {
    await db.execute(
      "INSERT INTO activity_log (kind, at) "
      "SELECT 'lesson', studied_at FROM lesson_progress",
    );
    await db.execute(
      "INSERT INTO activity_log (kind, at) "
      "SELECT 'flashcard', updated_at FROM word_progress",
    );
    await db.execute(
      "INSERT INTO activity_log (kind, at) "
      "SELECT 'quiz', taken_at FROM quiz_results",
    );
  }

  Future<void> _logActivity(Database db, String kind) async {
    await db.insert('activity_log', {
      'kind': kind,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
  }

  /// Adds XP for everything in the progress tables that has not been counted
  /// yet. Safe to run again and again: each XP event has a unique key, so
  /// nothing is ever counted twice.
  Future<void> _syncXp(Database db, {required int dailyGoal}) async {
    await db.rawInsert(
      "INSERT OR IGNORE INTO xp_events (event_key, kind, xp, at) "
      "SELECT 'lesson:' || word_id, 'lesson', ?, completed_at "
      "FROM lesson_progress WHERE completed_at IS NOT NULL",
      [XpRules.lessonCompleted],
    );
    await db.rawInsert(
      "INSERT OR IGNORE INTO xp_events (event_key, kind, xp, at) "
      "SELECT 'known:' || word_id, 'known', ?, updated_at "
      "FROM word_progress WHERE status = 'known'",
      [XpRules.wordLearned],
    );
    await db.rawInsert(
      "INSERT OR IGNORE INTO xp_events (event_key, kind, xp, at) "
      "SELECT 'review:' || word_id || ':' || "
      "date(updated_at / 1000, 'unixepoch', 'localtime'), 'review', ?, "
      "updated_at FROM word_progress WHERE status = 'review'",
      [XpRules.wordReviewed],
    );
    await db.rawInsert(
      "INSERT OR IGNORE INTO xp_events (event_key, kind, xp, at) "
      "SELECT 'quiz:' || id, 'quiz', "
      "correct * ? + CASE WHEN total > 0 AND correct = total THEN ? ELSE 0 END, "
      "taken_at FROM quiz_results",
      [XpRules.quizPerCorrect, XpRules.quizPerfectBonus],
    );
    await db.rawInsert(
      "INSERT OR IGNORE INTO xp_events (event_key, kind, xp, at) "
      "SELECT 'goal:' || day, 'goal', ?, MAX(at) FROM ("
      "SELECT date(at / 1000, 'unixepoch', 'localtime') AS day, at "
      "FROM activity_log) GROUP BY day HAVING COUNT(*) >= ?",
      [XpRules.dailyGoal, dailyGoal],
    );
  }

  // ---- Favorites ----

  Future<Set<String>> getFavoriteIds() async {
    final db = await database;
    final rows = await db.query('favorites');
    return rows.map((row) => row['word_id'] as String).toSet();
  }

  /// Adds the word to favorites, or removes it if already there.
  /// Returns true if the word is now a favorite.
  Future<bool> toggleFavorite(String wordId) async {
    final db = await database;
    final removed = await db.delete(
      'favorites',
      where: 'word_id = ?',
      whereArgs: [wordId],
    );
    if (removed > 0) return false;

    await db.insert('favorites', {
      'word_id': wordId,
      'created_at': DateTime.now().millisecondsSinceEpoch,
    });
    return true;
  }

  // ---- Word progress (flashcards) ----

  Future<void> setWordStatus(String wordId, String status) async {
    final db = await database;
    await db.insert(
      'word_progress',
      {
        'word_id': wordId,
        'status': status,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
    await _logActivity(db, 'flashcard');
  }

  /// Maps word id to its status ('known' or 'review').
  Future<Map<String, String>> getWordStatuses() async {
    final db = await database;
    final rows = await db.query('word_progress');
    return {
      for (final row in rows) row['word_id'] as String: row['status'] as String,
    };
  }

  // ---- Lesson progress ----

  /// Records that the student opened this lesson. Does nothing if it was
  /// already recorded, so reopening a lesson doesn't count again.
  Future<void> markLessonStudied(String wordId) async {
    final db = await database;
    final existing = await db.query(
      'lesson_progress',
      columns: ['word_id'],
      where: 'word_id = ?',
      whereArgs: [wordId],
      limit: 1,
    );
    if (existing.isNotEmpty) return;

    await db.insert('lesson_progress', {
      'word_id': wordId,
      'studied_at': DateTime.now().millisecondsSinceEpoch,
    });
    await _logActivity(db, 'lesson');
  }

  Future<void> setLessonCompleted(String wordId, bool completed) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final updated = await db.update(
      'lesson_progress',
      {'completed_at': completed ? now : null},
      where: 'word_id = ?',
      whereArgs: [wordId],
    );
    if (updated == 0) {
      await db.insert('lesson_progress', {
        'word_id': wordId,
        'studied_at': now,
        'completed_at': completed ? now : null,
      });
      await _logActivity(db, 'lesson');
    }
  }

  Future<({Set<String> studied, Set<String> completed})>
      getLessonProgress() async {
    final db = await database;
    final rows = await db.query('lesson_progress');
    return (
      studied: {for (final row in rows) row['word_id'] as String},
      completed: {
        for (final row in rows)
          if (row['completed_at'] != null) row['word_id'] as String,
      },
    );
  }

  // ---- Quiz results ----

  Future<void> saveQuizResult({
    required String level,
    required int total,
    required int correct,
    required List<String> missedWordIds,
  }) async {
    final db = await database;
    await db.insert('quiz_results', {
      'level': level,
      'total': total,
      'correct': correct,
      'missed_word_ids': missedWordIds.join(','),
      'taken_at': DateTime.now().millisecondsSinceEpoch,
    });
    await _logActivity(db, 'quiz');
  }

  Future<List<QuizResult>> getQuizResults() async {
    final db = await database;
    final rows = await db.query('quiz_results', orderBy: 'taken_at DESC');
    return [
      for (final row in rows)
        QuizResult(
          id: row['id'] as int,
          level: row['level'] as String,
          total: row['total'] as int,
          correct: row['correct'] as int,
          missedWordIds: (row['missed_word_ids'] as String)
              .split(',')
              .where((id) => id.isNotEmpty)
              .toList(),
          takenAt: DateTime.fromMillisecondsSinceEpoch(row['taken_at'] as int),
        ),
    ];
  }

  // ---- Unfinished quiz ----

  /// Saves the quiz in progress, replacing any earlier unfinished quiz.
  Future<void> saveQuizSession({
    required String level,
    required String questionsJson,
    required int total,
    required int index,
    required int score,
    required List<String> missedWordIds,
    required int? selected,
  }) async {
    final db = await database;
    await db.insert(
      'quiz_session',
      {
        'id': 1,
        'level': level,
        'questions': questionsJson,
        'total': total,
        'question_index': index,
        'score': score,
        'missed_word_ids': missedWordIds.join(','),
        'selected': selected,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// The unfinished quiz, or null if there isn't one.
  Future<Map<String, Object?>?> getQuizSession() async {
    final db = await database;
    final rows = await db.query(
      'quiz_session',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> clearQuizSession() async {
    final db = await database;
    await db.delete('quiz_session');
  }

  // ---- Activity ----

  /// Number of learning activities per local day, keyed 'yyyy-mm-dd'.
  Future<Map<String, int>> getActivityByDay() async {
    final db = await database;
    final rows = await db.rawQuery(
      "SELECT date(at / 1000, 'unixepoch', 'localtime') AS day, "
      "COUNT(*) AS n FROM activity_log GROUP BY day",
    );
    return {for (final row in rows) row['day'] as String: row['n'] as int};
  }

  // ---- XP, badges and daily challenge ----

  /// Counts any XP not yet counted from lessons, flashcards, quizzes and
  /// the daily goal.
  Future<void> syncXp({required int dailyGoal}) async {
    final db = await database;
    await _syncXp(db, dailyGoal: dailyGoal);
  }

  Future<int> getTotalXp() async {
    final db = await database;
    final rows = await db.rawQuery(
      'SELECT COALESCE(SUM(xp), 0) AS total FROM xp_events',
    );
    return (rows.first['total'] as num).toInt();
  }

  /// Adds one XP event. Returns false if this key was already counted.
  Future<bool> awardXp({
    required String eventKey,
    required String kind,
    required int xp,
  }) async {
    final db = await database;
    final existing = await db.query(
      'xp_events',
      columns: ['id'],
      where: 'event_key = ?',
      whereArgs: [eventKey],
      limit: 1,
    );
    if (existing.isNotEmpty) return false;

    await db.insert('xp_events', {
      'event_key': eventKey,
      'kind': kind,
      'xp': xp,
      'at': DateTime.now().millisecondsSinceEpoch,
    });
    return true;
  }

  Future<Set<String>> getUnlockedBadgeIds() async {
    final db = await database;
    final rows = await db.query('badges');
    return rows.map((row) => row['badge_id'] as String).toSet();
  }

  Future<void> unlockBadge(String badgeId) async {
    final db = await database;
    await db.insert(
      'badges',
      {
        'badge_id': badgeId,
        'unlocked_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  Future<String?> getChallengeId(String day) async {
    final db = await database;
    final rows = await db.query(
      'daily_challenge',
      where: 'day = ?',
      whereArgs: [day],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first['challenge_id'] as String;
  }

  Future<void> setChallengeId(String day, String challengeId) async {
    final db = await database;
    await db.insert(
      'daily_challenge',
      {'day': day, 'challenge_id': challengeId},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// [today] is a local date like '2026-11-03'.
  Future<LearningCounts> getLearningCounts({required String today}) async {
    final db = await database;

    Future<int> count(String sql, [List<Object?>? args]) async {
      final rows = await db.rawQuery(sql, args);
      return (rows.first.values.first as num?)?.toInt() ?? 0;
    }

    const eventDay = "date(at / 1000, 'unixepoch', 'localtime') = ?";
    const quizDay = "date(taken_at / 1000, 'unixepoch', 'localtime') = ?";

    return LearningCounts(
      lessonsCompleted: await count(
        'SELECT COUNT(*) FROM lesson_progress WHERE completed_at IS NOT NULL',
      ),
      wordsLearned: await count(
        "SELECT COUNT(*) FROM word_progress WHERE status = 'known'",
      ),
      quizzesTaken: await count('SELECT COUNT(*) FROM quiz_results'),
      perfectQuizzes: await count(
        'SELECT COUNT(*) FROM quiz_results WHERE total > 0 AND correct = total',
      ),
      goalDays: await count(
        "SELECT COUNT(*) FROM xp_events WHERE kind = 'goal'",
      ),
      challengesDone: await count(
        "SELECT COUNT(*) FROM xp_events WHERE kind = 'challenge'",
      ),
      todayLessons: await count(
        "SELECT COUNT(*) FROM xp_events WHERE kind = 'lesson' AND $eventDay",
        [today],
      ),
      todayKnown: await count(
        "SELECT COUNT(*) FROM xp_events WHERE kind = 'known' AND $eventDay",
        [today],
      ),
      todayQuizzes: await count(
        'SELECT COUNT(*) FROM quiz_results WHERE $quizDay',
        [today],
      ),
      todayFlashcards: await count(
        "SELECT COUNT(*) FROM activity_log WHERE kind = 'flashcard' "
        "AND $eventDay",
        [today],
      ),
      todayBestQuizPercent: await count(
        'SELECT COALESCE(MAX(correct * 100 / total), 0) FROM quiz_results '
        'WHERE total > 0 AND $quizDay',
        [today],
      ),
    );
  }

  
  // ---- My flashcards ----

  Future<void> _createCustomCardsTable(Database db) async {
    await db.execute('''
      CREATE TABLE custom_cards (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        front TEXT NOT NULL,
        back TEXT NOT NULL,
        status TEXT,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');
  }

  /// The student's own flashcards, newest first.
  Future<List<CustomCard>> getCustomCards() async {
    final db = await database;
    final rows = await db.query(
      'custom_cards',
      orderBy: 'created_at DESC, id DESC',
    );
    return [
      for (final row in rows)
        CustomCard(
          id: row['id'] as int,
          front: row['front'] as String,
          back: row['back'] as String,
          status: row['status'] as String?,
        ),
    ];
  }

  Future<void> addCustomCard({
    required String front,
    required String back,
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.insert('custom_cards', {
      'front': front,
      'back': back,
      'created_at': now,
      'updated_at': now,
    });
  }

  Future<void> updateCustomCard({
    required int id,
    required String front,
    required String back,
  }) async {
    final db = await database;
    await db.update(
      'custom_cards',
      {
        'front': front,
        'back': back,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<void> deleteCustomCard(int id) async {
    final db = await database;
    await db.delete('custom_cards', where: 'id = ?', whereArgs: [id]);
  }

  /// Saves Know It / Review Again for one of the student's own cards. It
  /// counts toward the daily goal and streak, but not toward XP or badges.
  Future<void> setCustomCardStatus(int id, String status) async {
    final db = await database;
    await db.update(
      'custom_cards',
      {
        'status': status,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    await _logActivity(db, 'custom');
  }
}
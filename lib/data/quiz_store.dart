import 'package:sqflite/sqflite.dart';

import '../models/bank_question.dart';
import 'app_database.dart';

/// SQLite storage for the quiz question bank and the quiz in progress.
class QuizStore {
  QuizStore._();
  static final QuizStore instance = QuizStore._();

  bool _tablesReady = false;

  Future<Database> _db() async {
    final db = await AppDatabase.instance.database;
    if (!_tablesReady) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS quiz_questions (
          id TEXT PRIMARY KEY,
          topic TEXT NOT NULL,
          instruction TEXT NOT NULL,
          prompt TEXT NOT NULL,
          hint TEXT,
          answer TEXT NOT NULL,
          wrong TEXT NOT NULL,
          explanation TEXT NOT NULL,
          group_key TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS quiz_bank_meta (
          meta_key TEXT PRIMARY KEY,
          meta_value TEXT NOT NULL
        )
      ''');
      await db.execute('''
        CREATE TABLE IF NOT EXISTS quiz_attempt_session (
          id INTEGER PRIMARY KEY,
          question_count INTEGER NOT NULL,
          questions TEXT NOT NULL,
          answers TEXT NOT NULL,
          current_index INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''');
      _tablesReady = true;
    }
    return db;
  }

  // ---- Question bank ----

  /// Rebuilds the stored questions when the lesson content has changed.
  Future<void> ensureBank({
    required List<BankQuestion> questions,
    required String fingerprint,
  }) async {
    final db = await _db();

    final meta = await db.query(
      'quiz_bank_meta',
      where: 'meta_key = ?',
      whereArgs: ['fingerprint'],
      limit: 1,
    );
    final current = meta.isEmpty ? null : meta.first['meta_value'] as String;
    final stored = Sqflite.firstIntValue(
          await db.rawQuery('SELECT COUNT(*) FROM quiz_questions'),
        ) ??
        0;
    if (current == fingerprint && stored == questions.length) return;

    await db.transaction((txn) async {
      await txn.delete('quiz_questions');
      final batch = txn.batch();
      for (final question in questions) {
        batch.insert('quiz_questions', question.toRow());
      }
      batch.insert(
        'quiz_bank_meta',
        {'meta_key': 'fingerprint', 'meta_value': fingerprint},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
      await batch.commit(noResult: true);
    });
  }

  /// Every question of one topic, in a random order chosen by SQLite.
  Future<List<BankQuestion>> randomQuestions(String topic) async {
    final db = await _db();
    final rows = await db.query(
      'quiz_questions',
      where: 'topic = ?',
      whereArgs: [topic],
      orderBy: 'RANDOM()',
    );
    return [for (final row in rows) BankQuestion.fromRow(row)];
  }

  // ---- Quiz in progress ----

  Future<void> saveSession({
    required int questionCount,
    required String questionsJson,
    required String answersJson,
    required int currentIndex,
  }) async {
    final db = await _db();
    await db.insert(
      'quiz_attempt_session',
      {
        'id': 1,
        'question_count': questionCount,
        'questions': questionsJson,
        'answers': answersJson,
        'current_index': currentIndex,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Saves the answers and the question the student is on.
  Future<void> saveProgress({
    required String answersJson,
    required int currentIndex,
  }) async {
    final db = await _db();
    await db.update(
      'quiz_attempt_session',
      {
        'answers': answersJson,
        'current_index': currentIndex,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      where: 'id = ?',
      whereArgs: [1],
    );
  }

  Future<Map<String, Object?>?> loadSession() async {
    final db = await _db();
    final rows = await db.query(
      'quiz_attempt_session',
      where: 'id = ?',
      whereArgs: [1],
      limit: 1,
    );
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> clearSession() async {
    final db = await _db();
    await db.delete('quiz_attempt_session');
  }
}
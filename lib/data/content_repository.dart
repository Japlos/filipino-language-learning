import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../models/bank_question.dart';
import '../models/word.dart';

/// Loads learning content from the JSON files in assets/data.
class ContentRepository {
  /// Vocabulary files, loaded in this order. To add more words, create a new
  /// JSON file in assets/data and add its path here.
  static const List<String> _vocabularyFiles = [
    'assets/data/vocabulary.json',
    'assets/data/vocabulary_2.json',
    'assets/data/vocabulary_3.json',
  ];

  static const String _grammarFile = 'assets/data/grammar_questions.json';

  List<Word>? _words;

  Future<List<Word>> loadWords() async {
    final cached = _words;
    if (cached != null) return cached;

    final words = <Word>[];
    for (final path in _vocabularyFiles) {
      final raw = await rootBundle.loadString(path);
      final list = jsonDecode(raw) as List;
      words.addAll(
        list.map((item) => Word.fromJson(item as Map<String, dynamic>)),
      );
    }

    _words = words;
    return words;
  }

  /// The hand-written grammar questions for the quiz.
  Future<List<BankQuestion>> loadGrammarQuestions() async {
    final raw = await rootBundle.loadString(_grammarFile);
    final list = jsonDecode(raw) as List;
    return [
      for (final item in list)
        BankQuestion.fromGrammarJson(item as Map<String, dynamic>),
    ];
  }
}
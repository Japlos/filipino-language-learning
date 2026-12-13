import 'dart:math';

import '../models/bank_question.dart';
import '../models/word.dart';

/// Builds the question bank from the vocabulary and the grammar questions.
class QuizBankBuilder {
  QuizBankBuilder._();

  /// Change this number to rebuild every stored question.
  static const int _version = 1;

  /// How many wrong answers are kept for each question. Each quiz uses three.
  static const int _wrongPool = 6;

  static List<BankQuestion> build(
    List<Word> words,
    List<BankQuestion> grammar, {
    Random? random,
  }) {
    final rng = random ?? Random();
    final questions = <BankQuestion>[];

    List<String> pickWrong(Word word, String Function(Word) text, String answer) {
      final candidates = <String>{
        for (final other in words)
          if (other.id != word.id && text(other) != answer) text(other),
      }.toList()
        ..shuffle(rng);
      return candidates.take(_wrongPool).toList();
    }

    for (final word in words) {
      final group = 'w:${word.id}';

      questions.add(
        BankQuestion(
          id: 'v:${word.id}:m',
          topic: QuizTopics.vocabulary,
          instruction: 'What does this word mean?',
          prompt: word.filipino,
          hint: word.pronunciation,
          answer: word.english,
          wrong: pickWrong(word, (w) => w.english, word.english),
          explanation: '"${word.filipino}" means "${word.english}". '
              '${word.definition}',
          groupKey: group,
        ),
      );

      questions.add(
        BankQuestion(
          id: 'v:${word.id}:r',
          topic: QuizTopics.vocabulary,
          instruction: 'Choose the Filipino word for:',
          prompt: word.english,
          answer: word.filipino,
          wrong: pickWrong(word, (w) => w.filipino, word.filipino),
          explanation: '"${word.english}" in Filipino is "${word.filipino}".\n'
              '${word.exampleFilipino}\n${word.exampleEnglish}',
          groupKey: group,
        ),
      );

      final blank = _blankSentence(word);
      if (blank != null) {
        questions.add(
          BankQuestion(
            id: 's:${word.id}',
            topic: QuizTopics.sentences,
            instruction: 'Choose the word that completes the sentence.',
            prompt: blank,
            hint: word.exampleEnglish,
            answer: word.filipino,
            wrong: pickWrong(word, (w) => w.filipino, word.filipino),
            explanation: '${word.exampleFilipino}\n${word.exampleEnglish}\n'
                '"${word.filipino}" means "${word.english}".',
            groupKey: group,
          ),
        );
      }
    }

    return [...questions, ...grammar];
  }

  /// A short code that changes whenever the content changes, so the stored
  /// questions are rebuilt only when they need to be.
  static String fingerprint(List<Word> words, List<BankQuestion> grammar) {
    var hash = 0x811c9dc5;
    void add(String text) {
      for (final unit in text.codeUnits) {
        hash ^= unit;
        hash = (hash * 0x01000193) & 0xFFFFFFFF;
      }
    }

    for (final word in words) {
      add('${word.id}|${word.filipino}|${word.english}|${word.exampleFilipino}|');
    }
    for (final question in grammar) {
      add('${question.id}|${question.prompt}|${question.answer}|');
    }
    return 'v$_version-${words.length}-${grammar.length}-'
        '${hash.toRadixString(16)}';
  }

  /// The example sentence with the word replaced by a blank, or null if the
  /// word can't be found in its sentence.
  static String? _blankSentence(Word word) {
    final pattern = RegExp(
      '\\b${RegExp.escape(word.filipino)}\\b',
      caseSensitive: false,
    );
    if (!pattern.hasMatch(word.exampleFilipino)) return null;
    return word.exampleFilipino.replaceFirst(pattern, '_____');
  }
}
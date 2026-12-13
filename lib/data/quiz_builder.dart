import 'dart:math';

import '../models/bank_question.dart';
import '../models/quiz_question.dart';
import 'quiz_store.dart';

/// Builds one quiz: exactly the number of questions asked for, all different,
/// mixed from vocabulary, sentences and grammar.
class QuizBuilder {
  QuizBuilder({Random? random}) : _random = random ?? Random();

  final Random _random;

  Future<List<QuizQuestion>> build(int count) async {
    final store = QuizStore.instance;
    final vocabulary = await store.randomQuestions(QuizTopics.vocabulary);
    final sentences = await store.randomQuestions(QuizTopics.sentences);
    final grammar = await store.randomQuestions(QuizTopics.grammar);

    final chosen = <BankQuestion>[];
    final usedIds = <String>{};
    final usedGroups = <String>{};

    void take(
      Iterable<BankQuestion> pool,
      int limit, {
      required bool uniqueGroups,
    }) {
      var left = limit;
      for (final question in pool) {
        if (left <= 0) break;
        if (usedIds.contains(question.id)) continue;
        if (uniqueGroups && usedGroups.contains(question.groupKey)) continue;
        chosen.add(question);
        usedIds.add(question.id);
        usedGroups.add(question.groupKey);
        left--;
      }
    }

    // About 25% grammar, 30% sentences, and the rest vocabulary.
    final grammarTarget = (count * 0.25).round();
    final sentenceTarget = (count * 0.30).round();
    final vocabularyTarget = count - grammarTarget - sentenceTarget;

    take(grammar, grammarTarget, uniqueGroups: true);
    take(sentences, sentenceTarget, uniqueGroups: true);
    take(vocabulary, vocabularyTarget, uniqueGroups: true);

    // If a topic ran short, fill the rest from everything that is left.
    final everything = [...vocabulary, ...sentences, ...grammar]
      ..shuffle(_random);
    take(everything, count - chosen.length, uniqueGroups: true);
    take(everything, count - chosen.length, uniqueGroups: false);

    chosen.shuffle(_random);
    return [for (final question in chosen.take(count)) _toQuestion(question)];
  }

  QuizQuestion _toQuestion(BankQuestion question) {
    final wrong = List.of(question.wrong)..shuffle(_random);
    final options = [question.answer, ...wrong.take(3)]..shuffle(_random);

    return QuizQuestion(
      id: question.id,
      topic: question.topic,
      instruction: question.instruction,
      prompt: question.prompt,
      hint: question.hint,
      options: options,
      correctIndex: options.indexOf(question.answer),
      explanation: question.explanation,
      wordId: question.wordId,
    );
  }
}
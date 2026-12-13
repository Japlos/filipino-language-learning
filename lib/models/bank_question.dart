import 'dart:convert';

/// The topics a quiz question can belong to.
class QuizTopics {
  QuizTopics._();

  static const String vocabulary = 'Vocabulary';
  static const String sentences = 'Sentences';
  static const String grammar = 'Grammar';
}

/// A question stored in the quiz bank (SQLite). The wrong answers are a pool:
/// each quiz picks three of them at random.
class BankQuestion {
  const BankQuestion({
    required this.id,
    required this.topic,
    required this.instruction,
    required this.prompt,
    required this.answer,
    required this.wrong,
    required this.explanation,
    required this.groupKey,
    this.hint,
  });

  final String id;
  final String topic;
  final String instruction;
  final String prompt;
  final String? hint;
  final String answer;
  final List<String> wrong;
  final String explanation;

  /// Questions with the same key are never in the same quiz.
  final String groupKey;

  /// The vocabulary word this question is about, if any.
  String? get wordId =>
      groupKey.startsWith('w:') ? groupKey.substring(2) : null;

  Map<String, Object?> toRow() => {
        'id': id,
        'topic': topic,
        'instruction': instruction,
        'prompt': prompt,
        'hint': hint,
        'answer': answer,
        'wrong': jsonEncode(wrong),
        'explanation': explanation,
        'group_key': groupKey,
      };

  factory BankQuestion.fromRow(Map<String, Object?> row) => BankQuestion(
        id: row['id'] as String,
        topic: row['topic'] as String,
        instruction: row['instruction'] as String,
        prompt: row['prompt'] as String,
        hint: row['hint'] as String?,
        answer: row['answer'] as String,
        wrong: (jsonDecode(row['wrong'] as String) as List).cast<String>(),
        explanation: row['explanation'] as String,
        groupKey: row['group_key'] as String,
      );

  factory BankQuestion.fromGrammarJson(Map<String, dynamic> json) =>
      BankQuestion(
        id: json['id'] as String,
        topic: QuizTopics.grammar,
        instruction: (json['instruction'] as String?) ?? 'Choose the best answer.',
        prompt: json['prompt'] as String,
        answer: json['answer'] as String,
        wrong: (json['wrong'] as List).cast<String>(),
        explanation: json['explanation'] as String,
        groupKey: 'g:${json['id']}',
      );
}
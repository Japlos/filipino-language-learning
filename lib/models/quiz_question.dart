/// One multiple-choice question in a quiz attempt. The options are already
/// shuffled, and [correctIndex] says which one is right.
class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.topic,
    required this.instruction,
    required this.prompt,
    required this.options,
    required this.correctIndex,
    required this.explanation,
    this.hint,
    this.wordId,
  });

  final String id;
  final String topic;
  final String instruction;
  final String prompt;
  final String? hint;
  final List<String> options;
  final int correctIndex;
  final String explanation;

  /// The vocabulary word this question is about, if any.
  final String? wordId;

  String get correctAnswer => options[correctIndex];

  /// Used to save an unfinished quiz on the phone.
  Map<String, Object?> toJson() => {
        'id': id,
        'topic': topic,
        'instruction': instruction,
        'prompt': prompt,
        'hint': hint,
        'options': options,
        'correctIndex': correctIndex,
        'explanation': explanation,
        'wordId': wordId,
      };

  factory QuizQuestion.fromJson(Map<String, dynamic> json) => QuizQuestion(
        id: json['id'] as String,
        topic: json['topic'] as String,
        instruction: json['instruction'] as String,
        prompt: json['prompt'] as String,
        hint: json['hint'] as String?,
        options: (json['options'] as List).cast<String>(),
        correctIndex: json['correctIndex'] as int,
        explanation: json['explanation'] as String,
        wordId: json['wordId'] as String?,
      );
}
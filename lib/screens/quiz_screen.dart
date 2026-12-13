import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../data/content_repository.dart';
import '../data/quiz_bank_builder.dart';
import '../data/quiz_builder.dart';
import '../data/quiz_store.dart';
import '../models/quiz_question.dart';
import '../models/quiz_result.dart';
import '../models/word.dart';
import '../providers/progress_provider.dart';
import '../providers/vocabulary_provider.dart';

enum _Phase { select, question, results }

enum _LeaveChoice { discard, later }

const Color _correctColor = Color(0xFF1F7A45);
const List<String> _letters = ['A', 'B', 'C', 'D'];
const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String _formatDate(DateTime date) =>
    '${_months[date.month - 1]} ${date.day}, ${date.year}';

class _QuizSize {
  const _QuizSize(this.count, this.description, this.minutes);

  final int count;
  final String description;
  final int minutes;
}

const List<_QuizSize> _sizes = [
  _QuizSize(25, 'A quick practice round. Great for a short study break.', 10),
  _QuizSize(50, 'A solid study session to test what you know.', 20),
  _QuizSize(75, 'A longer challenge to build your confidence.', 30),
  _QuizSize(
    100,
    'The full challenge. Take your time and go at your own pace.',
    40,
  ),
];

class QuizScreen extends StatefulWidget {
  const QuizScreen({super.key, this.isActive = true});

  /// True while the Quiz tab is the one being shown. The phone's Back button
  /// only asks about leaving the quiz when this tab is on screen.
  final bool isActive;

  @override
  State<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends State<QuizScreen> {
  _Phase _phase = _Phase.select;
  int _count = 25;
  List<QuizQuestion> _questions = [];
  List<int?> _answers = [];
  int _index = 0;

  /// The unfinished quiz saved on the phone, if there is one.
  Map<String, Object?>? _saved;
  int _savedAnswered = 0;

  bool _bankStarted = false;
  bool _bankReady = false;
  bool _bankFailed = false;
  bool _building = false;

  @override
  void initState() {
    super.initState();
    _loadSaved();
  }

  int get _correct {
    var total = 0;
    for (var i = 0; i < _questions.length; i++) {
      if (_answers[i] == _questions[i].correctIndex) total++;
    }
    return total;
  }

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  // ---- Question bank ----

  Future<void> _prepareBank(List<Word> words) async {
    try {
      final grammar = await ContentRepository().loadGrammarQuestions();
      await QuizStore.instance.ensureBank(
        questions: QuizBankBuilder.build(words, grammar),
        fingerprint: QuizBankBuilder.fingerprint(words, grammar),
      );
      if (mounted) setState(() => _bankReady = true);
    } catch (error) {
      debugPrint('Could not prepare the quiz questions: $error');
      if (mounted) setState(() => _bankFailed = true);
    }
  }

  void _retryBank() {
    setState(() {
      _bankFailed = false;
      _bankStarted = false;
    });
  }

  // ---- Saving and resuming ----

  Future<void> _loadSaved() async {
    try {
      final saved = await QuizStore.instance.loadSession();
      var answered = 0;
      if (saved != null) {
        final answers = jsonDecode(saved['answers'] as String) as List;
        answered = answers.where((answer) => answer != null).length;
      }
      if (!mounted) return;
      setState(() {
        _saved = saved;
        _savedAnswered = answered;
      });
    } catch (error) {
      debugPrint('Failed to load unfinished quiz: $error');
    }
  }

  Future<void> _persist() async {
    try {
      await QuizStore.instance.saveProgress(
        answersJson: jsonEncode(_answers),
        currentIndex: _index,
      );
    } catch (error) {
      debugPrint('Failed to save quiz progress: $error');
    }
  }

  Future<void> _clearSession() async {
    try {
      await QuizStore.instance.clearSession();
    } catch (error) {
      debugPrint('Failed to clear unfinished quiz: $error');
    }
    if (mounted) {
      setState(() {
        _saved = null;
        _savedAnswered = 0;
      });
    }
  }

  void _resume() {
    final saved = _saved;
    if (saved == null) return;

    try {
      final questions = [
        for (final item in jsonDecode(saved['questions'] as String) as List)
          QuizQuestion.fromJson(item as Map<String, dynamic>),
      ];
      final answers = [
        for (final item in jsonDecode(saved['answers'] as String) as List)
          item as int?,
      ];
      final index = saved['current_index'] as int;

      if (questions.isEmpty ||
          answers.length != questions.length ||
          index < 0 ||
          index >= questions.length) {
        throw StateError('The saved quiz is not valid');
      }

      setState(() {
        _count = questions.length;
        _questions = questions;
        _answers = answers;
        _index = index;
        _phase = _Phase.question;
      });
    } catch (error) {
      debugPrint('Could not resume quiz: $error');
      _clearSession();
      _toast('Could not resume that quiz. Please start a new one.');
    }
  }

  // ---- Starting a quiz ----

  Future<void> _start(int count) async {
    if (_building) return;
    setState(() => _building = true);

    try {
      final questions = await QuizBuilder().build(count);
      if (!mounted) return;
      if (questions.isEmpty) {
        _toast('Could not make a quiz. Please try again.');
        return;
      }

      final answers = List<int?>.filled(questions.length, null);
      await QuizStore.instance.saveSession(
        questionCount: questions.length,
        questionsJson: jsonEncode([for (final q in questions) q.toJson()]),
        answersJson: jsonEncode(answers),
        currentIndex: 0,
      );
      if (!mounted) return;

      setState(() {
        _count = count;
        _questions = questions;
        _answers = answers;
        _index = 0;
        _saved = null;
        _savedAnswered = 0;
        _phase = _Phase.question;
      });
    } catch (error) {
      debugPrint('Could not start the quiz: $error');
      if (mounted) _toast('Could not make a quiz. Please try again.');
    } finally {
      if (mounted) setState(() => _building = false);
    }
  }

  // ---- Answering ----

  void _choose(int option) {
    setState(() => _answers[_index] = option);
    _persist();
  }

  void _previous() {
    if (_index == 0) return;
    setState(() => _index--);
    _persist();
  }

  void _next() {
    if (_index >= _questions.length - 1) return;
    setState(() => _index++);
    _persist();
  }

  Future<void> _submit() async {
    final unanswered = _answers.where((answer) => answer == null).length;

    if (unanswered > 0) {
      final submit = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Submit your quiz?'),
          content: Text(
            'You have $unanswered unanswered '
            '${unanswered == 1 ? 'question' : 'questions'}. '
            'They will be counted as incorrect.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Go back'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Submit'),
            ),
          ],
        ),
      );
      if (submit != true || !mounted) return;
    }

    final progress = context.read<ProgressProvider>();
    final total = _questions.length;
    final correct = _correct;
    final missedWordIds = <String>[
      for (var i = 0; i < total; i++)
        if (_answers[i] != _questions[i].correctIndex &&
            _questions[i].wordId != null)
          _questions[i].wordId!,
    ];

    setState(() => _phase = _Phase.results);
    await _clearSession();
    await progress.saveQuizResult(
      level: 'mixed',
      total: total,
      correct: correct,
      missedWordIds: missedWordIds,
    );
  }

  // ---- Leaving ----

  Future<void> _confirmLeave() async {
    final choice = await showDialog<_LeaveChoice>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Leave this quiz?'),
        content: const Text(
          'Continue Later saves your answers so you can pick up where you '
          'stopped. Discard deletes this quiz.',
        ),
        actions: [
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: () =>
                Navigator.of(dialogContext).pop(_LeaveChoice.discard),
            child: const Text('Discard'),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.of(dialogContext).pop(_LeaveChoice.later),
            child: const Text('Continue Later'),
          ),
        ],
      ),
    );

    if (choice == null || !mounted) return;

    if (choice == _LeaveChoice.later) {
      await _persist();
      await _loadSaved();
    } else {
      await _clearSession();
    }

    if (!mounted) return;
    setState(() => _phase = _Phase.select);
  }

  // ---- Build ----

  @override
  Widget build(BuildContext context) {
    final vocab = context.watch<VocabularyProvider>();
    final progress = context.watch<ProgressProvider>();

    if (!_bankStarted && !vocab.isLoading && vocab.words.isNotEmpty) {
      _bankStarted = true;
      final words = vocab.words;
      WidgetsBinding.instance.addPostFrameCallback((_) => _prepareBank(words));
    }

    // While answering questions on this tab, the phone's Back button asks
    // whether to discard or continue later instead of closing the app.
    return PopScope(
      canPop: !(widget.isActive && _phase == _Phase.question),
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) _confirmLeave();
      },
      child: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              key: ValueKey('${_phase.name}-$_index'),
              padding: const EdgeInsets.all(20),
              children: _buildContent(vocab, progress),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildContent(
    VocabularyProvider vocab,
    ProgressProvider progress,
  ) {
    if (vocab.isLoading) {
      return const [
        SizedBox(height: 80),
        Center(child: CircularProgressIndicator()),
      ];
    }
    if (vocab.error != null) {
      return [
        const SizedBox(height: 40),
        Center(
          child: Column(
            children: [
              Text(vocab.error!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: vocab.load,
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      ];
    }

    return switch (_phase) {
      _Phase.select => _buildSelect(progress),
      _Phase.question => _buildQuestion(),
      _Phase.results => _buildResults(),
    };
  }

  // ---- Quiz selection ----

  List<Widget> _buildSelect(ProgressProvider progress) {
    final textTheme = Theme.of(context).textTheme;
    final saved = _saved;
    final canStart = _bankReady && !_building;

    return [
      Text(
        'Quiz',
        style: textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 4),
      Text(
        'Choose how many questions you want to answer.',
        style: textTheme.bodyLarge?.copyWith(color: AppColors.textMuted),
      ),
      const SizedBox(height: 20),
      if (saved != null) ...[
        _ResumeCard(
          answered: _savedAnswered,
          total: saved['question_count'] as int,
          onResume: _resume,
          onDiscard: _clearSession,
        ),
        const SizedBox(height: 20),
      ],
      if (!_bankReady) ...[
        _PreparingNote(failed: _bankFailed, onRetry: _retryBank),
        const SizedBox(height: 12),
      ],
      for (final size in _sizes)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _QuizSizeCard(
            size: size,
            enabled: canStart,
            onStart: () => _start(size.count),
          ),
        ),
      Text(
        saved != null
            ? 'Questions are picked at random from vocabulary, sentences, and '
                'grammar, so every quiz is different. Starting a new quiz '
                'replaces your unfinished one.'
            : 'Questions are picked at random from vocabulary, sentences, and '
                'grammar, so every quiz is different.',
        textAlign: TextAlign.center,
        style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
      ),
      if (progress.results.isNotEmpty) ...[
        const SizedBox(height: 28),
        Text(
          'Quiz history',
          style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 12),
        _HistoryList(results: progress.results),
      ],
    ];
  }

  // ---- Questions ----

  List<Widget> _buildQuestion() {
    final textTheme = Theme.of(context).textTheme;
    final question = _questions[_index];
    final selected = _answers[_index];
    final isLast = _index == _questions.length - 1;
    final answered = _answers.where((answer) => answer != null).length;
    final hint = question.hint;

    return [
      Row(
        children: [
          IconButton(
            onPressed: _confirmLeave,
            tooltip: 'Leave quiz',
            icon: const Icon(Icons.arrow_back_rounded),
          ),
          Expanded(
            child: Text(
              'Question ${_index + 1} of ${_questions.length}',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          Text(
            '$answered answered',
            style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: (_index + 1) / _questions.length,
          minHeight: 8,
          backgroundColor: AppColors.blue.withValues(alpha: 0.1),
          color: AppColors.blue,
        ),
      ),
      const SizedBox(height: 16),
      Card(
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Text(
                  question.topic.toUpperCase(),
                  style: textTheme.labelSmall?.copyWith(
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  question.instruction,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  question.prompt,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.blue,
                  ),
                ),
                if (hint != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    hint,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < question.options.length; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _AnswerOption(
            letter: _letters[i],
            label: question.options[i],
            selected: selected == i,
            onTap: () => _choose(i),
          ),
        ),
      const SizedBox(height: 8),
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _index == 0 ? null : _previous,
              child: const FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Previous'),
              ),
            ),
          ),
          Expanded(
            child: FilledButton(
              onPressed: isLast ? _submit : _next,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(isLast ? 'Submit Quiz' : 'Next Question'),
              ),
            ),
          ),
        ],
      ),
    ];
  }

  // ---- Results ----

  List<Widget> _buildResults() {
    final textTheme = Theme.of(context).textTheme;
    final total = _questions.length;
    final correct = _correct;
    final incorrect = total - correct;
    final percent = total == 0 ? 0 : (correct * 100 / total).round();

    final feedback = percent >= 90
        ? 'Napakahusay! Excellent work.'
        : percent >= 75
            ? 'Magaling! Great job.'
            : percent >= 50
                ? 'Mabuti! Good effort. Keep practicing.'
                : 'Kaya mo ito! Review your lessons and try again.';

    

    return [
      Card(
        child: SizedBox(
          width: double.infinity,
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const Icon(
                  Icons.emoji_events_rounded,
                  size: 56,
                  color: AppColors.sun,
                ),
                const SizedBox(height: 12),
                Text(
                  feedback,
                  textAlign: TextAlign.center,
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Final score',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                Text(
                  '$correct / $total',
                  style: textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: AppColors.blue,
                  ),
                ),
                Text(
                  '$percent%',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    color: percent >= 70 ? _correctColor : AppColors.red,
                  ),
                ),
                const SizedBox(height: 20),
                Row(
                  spacing: 10,
                  children: [
                    Expanded(
                      child: _StatTile(
                        label: 'Total',
                        value: '$total',
                        color: AppColors.blue,
                      ),
                    ),
                    Expanded(
                      child: _StatTile(
                        label: 'Correct',
                        value: '$correct',
                        color: _correctColor,
                      ),
                    ),
                    Expanded(
                      child: _StatTile(
                        label: 'Incorrect',
                        value: '$incorrect',
                        color: AppColors.red,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      const SizedBox(height: 16),
      FilledButton(
        onPressed: _building ? null : () => _start(_count),
        child: const Text('Try Again'),
      ),
      const SizedBox(height: 10),
      OutlinedButton(
        onPressed: () => setState(() => _phase = _Phase.select),
        child: const Text('Back to Quiz Selection'),
      ),
            const SizedBox(height: 28),
      Text(
        'Answer review',
        style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 4),
      Text(
        'See every question, your answer, and the correct answer.',
        style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
      ),
      const SizedBox(height: 12),
      for (var i = 0; i < total; i++)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: _ReviewCard(
            number: i + 1,
            question: _questions[i],
            chosen: _answers[i],
          ),
        ),
    ];
  }
}

class _QuizSizeCard extends StatelessWidget {
  const _QuizSizeCard({
    required this.size,
    required this.enabled,
    required this.onStart,
  });

  final _QuizSize size;
  final bool enabled;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: enabled ? onStart : null,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 64,
                    height: 64,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.blue,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Text(
                      '${size.count}',
                      style: textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${size.count} Questions',
                          style: textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          size.description,
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 16,
                              color: AppColors.textMuted,
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'About ${size.minutes} minutes',
                              style: textTheme.bodySmall?.copyWith(
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: enabled ? onStart : null,
                  child: const Text('Start Quiz'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PreparingNote extends StatelessWidget {
  const _PreparingNote({required this.failed, required this.onRetry});

  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: failed
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Could not prepare the quiz questions.'),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: onRetry,
                    child: const Text('Try again'),
                  ),
                ],
              )
            : const Row(
                children: [
                  SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(width: 12),
                  Text('Preparing your questions...'),
                ],
              ),
      ),
    );
  }
}

class _ResumeCard extends StatelessWidget {
  const _ResumeCard({
    required this.answered,
    required this.total,
    required this.onResume,
    required this.onDiscard,
  });

  final int answered;
  final int total;
  final VoidCallback onResume;
  final VoidCallback onDiscard;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.blue, width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.play_circle_rounded, color: AppColors.blue),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Continue your quiz',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              '$total-question quiz · $answered of $total answered',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: total == 0 ? 0 : answered / total,
                minHeight: 8,
                backgroundColor: AppColors.blue.withValues(alpha: 0.1),
                color: AppColors.blue,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              spacing: 12,
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: onResume,
                    child: const Text('Resume quiz'),
                  ),
                ),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDiscard,
                    child: const Text('Discard'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerOption extends StatelessWidget {
  const _AnswerOption({
    required this.letter,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String letter;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.blue.withValues(alpha: 0.08) : Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected
                ? AppColors.blue
                : AppColors.blue.withValues(alpha: 0.3),
            width: selected ? 2 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: selected ? AppColors.blue : Colors.transparent,
                      border: Border.all(
                        color: AppColors.blue.withValues(
                          alpha: selected ? 1 : 0.5,
                        ),
                      ),
                    ),
                    child: Text(
                      letter,
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: selected ? Colors.white : AppColors.blue,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      label,
                      style: textTheme.bodyLarge?.copyWith(
                        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.number,
    required this.question,
    required this.chosen,
  });

  final int number;
  final QuizQuestion question;
  final int? chosen;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isCorrect = chosen == question.correctIndex;
    final statusColor = isCorrect ? _correctColor : AppColors.red;
    final yourAnswer = chosen == null ? 'No answer' : question.options[chosen!];
    final hint = question.hint;

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: statusColor.withValues(alpha: 0.4)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Question $number',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  _StatusBadge(isCorrect: isCorrect),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                question.instruction,
                style: textTheme.bodySmall?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                question.prompt,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.blue,
                ),
              ),
              if (hint != null) ...[
                const SizedBox(height: 2),
                Text(
                  hint,
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _AnswerLine(
                label: 'Your answer',
                value: yourAnswer,
                color: statusColor,
              ),
              const SizedBox(height: 8),
              _AnswerLine(
                label: 'Correct answer',
                value: question.correctAnswer,
                color: _correctColor,
              ),
              if (!isCorrect) ...[
                const SizedBox(height: 10),
                Text(question.explanation, style: textTheme.bodyMedium),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.isCorrect});

  final bool isCorrect;

  @override
  Widget build(BuildContext context) {
    final color = isCorrect ? _correctColor : AppColors.red;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          Icon(
            isCorrect ? Icons.check_circle_rounded : Icons.cancel_rounded,
            size: 16,
            color: color,
          ),
          Text(
            isCorrect ? 'Correct' : 'Incorrect',
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }
}

class _AnswerLine extends StatelessWidget {
  const _AnswerLine({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
        ),
        Text(
          value,
          style: textTheme.bodyLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}

class _HistoryList extends StatelessWidget {
  const _HistoryList({required this.results});

  final List<QuizResult> results;

  static const int _shown = 10;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final recent = results.take(_shown).toList();
    final hidden = results.length - recent.length;

    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          children: [
            for (final result in recent)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${result.total} questions',
                            style: textTheme.bodyLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            _formatDate(result.takenAt),
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${result.correct} / ${result.total}',
                      style: textTheme.bodyLarge,
                    ),
                    const SizedBox(width: 12),
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${result.percent}%',
                        textAlign: TextAlign.end,
                        style: textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: result.percent >= 70
                              ? _correctColor
                              : AppColors.red,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            if (hidden > 0)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  '+ $hidden earlier ${hidden == 1 ? 'attempt' : 'attempts'}',
                  style: textTheme.bodySmall?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
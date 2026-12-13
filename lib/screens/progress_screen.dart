import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/theme/app_colors.dart';
import '../data/app_database.dart' show WordStatus;
import '../models/quiz_result.dart';
import '../models/word.dart';
import '../providers/progress_provider.dart';
import '../providers/vocabulary_provider.dart';
import 'flashcards_screen.dart';

const Color _goodColor = Color(0xFF1F7A45);

class ProgressScreen extends StatelessWidget {
  const ProgressScreen({super.key});

  /// Words missed in the last 5 quizzes or marked "Review Again", minus any
  /// the student has since marked "Know It".
  List<Word> _wordsToReview(
    VocabularyProvider vocab,
    ProgressProvider progress,
  ) {
    final missedIds = <String>{
      for (final result in progress.results.take(5)) ...result.missedWordIds,
    };

    return vocab.words.where((word) {
      final status = vocab.statusOf(word.id);
      if (status == WordStatus.known) return false;
      return status == WordStatus.review || missedIds.contains(word.id);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final vocab = context.watch<VocabularyProvider>();
    final progress = context.watch<ProgressProvider>();
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                'Progress',
                style: textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'See how your Filipino is growing.',
                style: textTheme.bodyLarge?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 20),
              if (vocab.isLoading)
                const Padding(
                  padding: EdgeInsets.only(top: 60),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (vocab.error != null)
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
                )
              else
                ..._buildContent(context, vocab, progress),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _buildContent(
    BuildContext context,
    VocabularyProvider vocab,
    ProgressProvider progress,
  ) {
    final total = vocab.words.length;
    final hasQuizzes = progress.quizzesTaken > 0;

    final stats = [
      _Stat(Icons.menu_book_rounded, AppColors.blue,
          '${vocab.completedCount} / $total', 'Lessons completed'),
      _Stat(Icons.visibility_rounded, AppColors.blue,
          '${vocab.studiedCount} / $total', 'Words studied'),
      _Stat(Icons.style_rounded, _goodColor, '${vocab.knownCount}',
          'Words learned'),
      _Stat(Icons.quiz_rounded, AppColors.red, '${progress.quizzesTaken}',
          'Quizzes taken'),
      _Stat(Icons.track_changes_rounded, AppColors.red,
          hasQuizzes ? '${progress.accuracyPercent}%' : '-', 'Quiz accuracy'),
      _Stat(Icons.emoji_events_rounded, AppColors.blue,
          hasQuizzes ? '${progress.bestPercent}%' : '-', 'Best score'),
    ];

    final toReview = _wordsToReview(vocab, progress);

    return [
      LayoutBuilder(
        builder: (context, constraints) {
          const gap = 12.0;
          final columns = constraints.maxWidth >= 560 ? 3 : 2;
          final width = (constraints.maxWidth - gap * (columns - 1)) / columns;

          return Wrap(
            spacing: gap,
            runSpacing: gap,
            children: [
              for (final stat in stats)
                SizedBox(width: width, child: _StatCard(stat: stat)),
            ],
          );
        },
      ),
      const SizedBox(height: 20),
      _SectionCard(
        title: 'By category',
        child: Column(
          children: [
            for (final category in vocab.categories)
              _CategoryRow(
                name: category,
                done: vocab.words
                    .where((w) =>
                        w.category == category && vocab.isCompleted(w.id))
                    .length,
                total: vocab.words.where((w) => w.category == category).length,
              ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _SectionCard(
        title: 'Words to review',
        child: _buildReview(context, toReview),
      ),
      const SizedBox(height: 16),
      _SectionCard(
        title: 'Recent quizzes',
        child: progress.results.isEmpty
            ? Text(
                'No quizzes yet. Take one in the Quiz tab.',
                style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                      color: AppColors.textMuted,
                    ),
              )
            : Column(
                children: [
                  for (final result in progress.results.take(5))
                    _QuizRow(result: result),
                ],
              ),
      ),
    ];
  }

  Widget _buildReview(BuildContext context, List<Word> toReview) {
    final textTheme = Theme.of(context).textTheme;

    if (toReview.isEmpty) {
      return Text(
        'Nothing to review right now. Magaling!',
        style: textTheme.bodyLarge?.copyWith(color: AppColors.textMuted),
      );
    }

    const maxShown = 8;
    final shown = toReview.take(maxShown).toList();
    final hidden = toReview.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final word in shown)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: word.filipino,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.blue,
                    ),
                  ),
                  TextSpan(text: '  ·  ${word.english}'),
                ],
              ),
              style: textTheme.bodyLarge,
            ),
          ),
        if (hidden > 0)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              '+ $hidden more',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ),
        const SizedBox(height: 12),
        SizedBox(
          width: double.infinity,
          child: FilledButton.icon(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => FlashcardsScreen(practiceWords: toReview),
              ),
            ),
            icon: const Icon(Icons.style_rounded),
            label: const Text('Practice these with Flashcards'),
          ),
        ),
      ],
    );
  }
}

class _Stat {
  const _Stat(this.icon, this.color, this.value, this.label);

  final IconData icon;
  final Color color;
  final String value;
  final String label;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.stat});

  final _Stat stat;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: stat.color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(stat.icon, color: stat.color, size: 20),
            ),
            const SizedBox(height: 10),
            Text(
              stat.value,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            Text(
              stat.label,
              style: textTheme.bodySmall?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const SizedBox(height: 12),
              child,
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryRow extends StatelessWidget {
  const _CategoryRow({
    required this.name,
    required this.done,
    required this.total,
  });

  final String name;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(name, style: textTheme.bodyLarge)),
              Text(
                '$done / $total',
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: total == 0 ? 0 : done / total,
              minHeight: 8,
              backgroundColor: AppColors.blue.withValues(alpha: 0.1),
              color: AppColors.blue,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuizRow extends StatelessWidget {
  const _QuizRow({required this.result});

  final QuizResult result;

  static const List<String> _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final date = result.takenAt;
    final color = result.percent >= 70 ? _goodColor : AppColors.red;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${result.levelLabel} quiz',
                  style: textTheme.bodyLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  '${_months[date.month - 1]} ${date.day}',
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
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
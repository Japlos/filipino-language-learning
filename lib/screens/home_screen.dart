import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_tab.dart';
import '../core/theme/app_colors.dart';
import '../data/app_database.dart' show WordStatus;
import '../models/word.dart';
import '../providers/activity_provider.dart';
import '../providers/progress_provider.dart';
import '../providers/vocabulary_provider.dart';
import 'flashcards_screen.dart';
import 'word_detail_screen.dart';
import '../widgets/gamification_cards.dart';
import 'achievements_screen.dart';
import '../models/gamification.dart';
import '../providers/gamification_provider.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key, required this.onNavigate});

  /// Switches the bottom navigation to the tab at this position.
  final ValueChanged<int> onNavigate;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour >= 18 || hour < 4) return 'Magandang gabi!';
    if (hour < 11) return 'Magandang umaga!';
    if (hour < 13) return 'Magandang tanghali!';
    return 'Magandang hapon!';
  }

  /// Takes the student to the tab where today's challenge can be done.
  void _openChallenge(BuildContext context) {
    final challenge = context.read<GamificationProvider>().challenge;
    if (challenge == null) return;

    if (challenge.done) {
      _open(context, const AchievementsScreen());
      return;
    }

    final tab = switch (challenge.def.kind) {
      ChallengeKind.lessons => AppTab.lessons,
      ChallengeKind.known || ChallengeKind.flashcards => AppTab.flashcards,
      ChallengeKind.quizzes || ChallengeKind.quizScore => AppTab.quiz,
    };
    onNavigate(tab);
  }
  /// Opens a screen on top of the tabs, then refreshes today's activity.
  Future<void> _open(BuildContext context, Widget screen) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => screen),
    );
    if (context.mounted) {
      context.read<ActivityProvider>().load();
    }
  }
    /// Switches to the Lessons tab first, so Back from the lesson returns there.
  Future<void> _openLesson(BuildContext context, Word word) async {
    onNavigate(AppTab.lessons);
    await _open(context, WordDetailScreen(word: word));
  }

  List<_Activity> _recommendations(
    BuildContext context,
    VocabularyProvider vocab,
    ProgressProvider progress,
  ) {
    final nextLesson =
        vocab.words.where((word) => !vocab.isCompleted(word.id)).firstOrNull;

    final reviewWords = vocab.words
        .where((word) => vocab.statusOf(word.id) == WordStatus.review)
        .toList();
    final toLearn = vocab.words.length - vocab.knownCount;
    final lastQuiz = progress.results.firstOrNull;

    return [
      if (nextLesson != null)
        _Activity(
          icon: Icons.menu_book_rounded,
          title: 'Next lesson: ${nextLesson.filipino}',
          subtitle:
              '${nextLesson.category} · ${nextLesson.difficulty.label}',
                    onTap: () => _openLesson(context, nextLesson),
        )
      else
        _Activity(
          icon: Icons.menu_book_rounded,
          title: 'Review your lessons',
          subtitle: 'Vocabulary · all lessons completed',
          onTap: () => onNavigate(AppTab.lessons),
        ),
      if (reviewWords.isNotEmpty)
        _Activity(
          icon: Icons.style_rounded,
          title: 'Review ${reviewWords.length} '
              '${reviewWords.length == 1 ? 'word' : 'words'}',
          subtitle: 'Flashcards · marked Review Again',
          onTap: () =>
              _open(context, FlashcardsScreen(practiceWords: reviewWords)),
        )
      else
        _Activity(
          icon: Icons.style_rounded,
          title: toLearn > 0 ? 'Learn new words' : 'Review learned words',
          subtitle: toLearn > 0
              ? 'Flashcards · $toLearn to go'
              : 'Flashcards · every word learned',
          onTap: () => onNavigate(AppTab.flashcards),
        ),
      _Activity(
        icon: Icons.quiz_rounded,
        title: 'Take a quiz',
        subtitle: lastQuiz == null
            ? 'Quiz · choose 25 to 100 questions'
            : 'Quiz · last score ${lastQuiz.percent}%',
        onTap: () => onNavigate(AppTab.quiz),
      ),
      _Activity(
        icon: Icons.bar_chart_rounded,
        title: 'Check your progress',
        subtitle:
            '${vocab.completedCount} of ${vocab.words.length} lessons completed',
        onTap: () => onNavigate(AppTab.progress),
      ),
    ];
  }

  Widget _buildRecommended(
    BuildContext context,
    VocabularyProvider vocab,
    ProgressProvider progress,
  ) {
    if (vocab.isLoading) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: CircularProgressIndicator(),
        ),
      );
    }
    if (vocab.error != null) {
      return Text(vocab.error!);
    }
    return _RecommendedList(
      activities: _recommendations(context, vocab, progress),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final vocab = context.watch<VocabularyProvider>();
    final progress = context.watch<ProgressProvider>();
    final activity = context.watch<ActivityProvider>();

    final streak = activity.streakDays;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                Text(
                  _greeting(),
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Ready to learn some Filipino today?',
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: _StatCard(
                        icon: Icons.local_fire_department_rounded,
                        color: AppColors.red,
                        value: '$streak ${streak == 1 ? 'day' : 'days'}',
                        label: 'Learning streak',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _StatCard(
                        icon: Icons.style_rounded,
                        color: AppColors.blue,
                        value:
                            '${vocab.knownCount} / ${vocab.words.length}',
                        label: 'Words learned',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _DailyGoalCard(
                  done: activity.todayCount,
                  total: ActivityProvider.dailyGoal,
                ),
                                const SizedBox(height: 12),
                LevelCard(
                  onTap: () => _open(context, const AchievementsScreen()),
                ),
                const SizedBox(height: 12),
                                ChallengeCard(
                  onTap: () => _openChallenge(context),
                ),
                const SizedBox(height: 28),
                Text(
                  'Recommended for you',
                  style: textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                _buildRecommended(context, vocab, progress),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
  });

  final IconData icon;
  final Color color;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    value,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  Text(
                    label,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DailyGoalCard extends StatelessWidget {
  const _DailyGoalCard({required this.done, required this.total});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final remaining = total - done;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Daily goal',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '$done / $total activities',
                  style: textTheme.bodyMedium?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (done / total).clamp(0.0, 1.0).toDouble(),
                minHeight: 10,
                backgroundColor: AppColors.blue.withValues(alpha: 0.1),
                color: AppColors.blue,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              remaining > 0
                  ? '$remaining more to reach today\'s goal. Kaya mo ito!'
                  : 'Goal reached! Magaling!',
              style: textTheme.bodyMedium?.copyWith(
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'A new lesson, a flashcard, or a finished quiz each count as one.',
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

class _Activity {
  const _Activity({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
}

class _RecommendedList extends StatelessWidget {
  const _RecommendedList({required this.activities});

  final List<_Activity> activities;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 12.0;
        final columns = constraints.maxWidth >= 560 ? 2 : 1;
        final cardWidth = (constraints.maxWidth - gap * (columns - 1)) / columns;

        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final activity in activities)
              SizedBox(
                width: cardWidth,
                child: _ActivityCard(activity: activity),
              ),
          ],
        );
      },
    );
  }
}

class _ActivityCard extends StatelessWidget {
  const _ActivityCard({required this.activity});

  final _Activity activity;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: activity.onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.sun.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(activity.icon, color: AppColors.blue),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      activity.title,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      activity.subtitle,
                      style: textTheme.bodySmall?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
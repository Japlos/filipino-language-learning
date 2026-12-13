import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../models/gamification.dart';
import '../providers/gamification_provider.dart';
import '../widgets/gamification_cards.dart';

const Color _doneColor = Color(0xFF1F7A45);
const int _levelsShown = 6;

class AchievementsScreen extends StatelessWidget {
  const AchievementsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final game = context.watch<GamificationProvider>();
    final textTheme = Theme.of(context).textTheme;
    final earned = game.unlockedBadgeIds;

    return Scaffold(
      appBar: AppBar(title: const Text('Achievements')),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const LevelCard(),
              const SizedBox(height: 12),
              const ChallengeCard(),
              const SizedBox(height: 24),
              Text(
                'Badges · ${earned.length} / ${allBadges.length}',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  const gap = 12.0;
                  final columns = constraints.maxWidth >= 560 ? 3 : 2;
                  final width =
                      (constraints.maxWidth - gap * (columns - 1)) / columns;

                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final badge in allBadges)
                        SizedBox(
                          width: width,
                          child: _BadgeTile(
                            badge: badge,
                            earned: earned.contains(badge.id),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              Text(
                'Levels',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    children: [
                      for (var level = 1; level <= _levelsShown; level++)
                        _LevelRow(level: level, current: game.level),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'How to earn XP',
                style: textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 12),
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Column(
                    children: [
                      _XpRuleRow(
                        'Complete a lesson',
                        '+${XpRules.lessonCompleted} XP',
                      ),
                      _XpRuleRow(
                        'Learn a word with Know It',
                        '+${XpRules.wordLearned} XP',
                      ),
                      _XpRuleRow(
                        'Review Again (once per word a day)',
                        '+${XpRules.wordReviewed} XP',
                      ),
                      _XpRuleRow(
                        'Each correct quiz answer',
                        '+${XpRules.quizPerCorrect} XP',
                      ),
                      _XpRuleRow(
                        'Perfect quiz score',
                        '+${XpRules.quizPerfectBonus} XP',
                      ),
                      _XpRuleRow(
                        'Reach the daily goal',
                        '+${XpRules.dailyGoal} XP',
                      ),
                      _XpRuleRow(
                        'Complete the daily challenge',
                        '+${XpRules.dailyChallenge} XP',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BadgeTile extends StatelessWidget {
  const _BadgeTile({required this.badge, required this.earned});

  final BadgeDef badge;
  final bool earned;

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
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: earned
                    ? AppColors.sun.withValues(alpha: 0.45)
                    : Colors.black.withValues(alpha: 0.06),
                shape: BoxShape.circle,
              ),
              child: Icon(
                earned ? badge.icon : Icons.lock_outline_rounded,
                color: earned ? AppColors.blue : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              badge.title,
              style: textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: earned ? AppColors.textDark : AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              badge.description,
              style: textTheme.bodySmall?.copyWith(color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }
}

class _LevelRow extends StatelessWidget {
  const _LevelRow({required this.level, required this.current});

  final int level;
  final int current;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final unlocked = current >= level;
    final isCurrent = current == level;

    return ListTile(
      leading: Icon(
        unlocked ? Icons.check_circle_rounded : Icons.lock_outline_rounded,
        color: unlocked ? _doneColor : AppColors.textMuted,
      ),
      title: Text(
        'Level $level · ${LevelInfo.titleFor(level)}',
        style: textTheme.titleSmall?.copyWith(
          fontWeight: isCurrent ? FontWeight.w800 : FontWeight.w600,
          color: unlocked ? AppColors.textDark : AppColors.textMuted,
        ),
      ),
      subtitle: Text(LevelInfo.meaningFor(level)),
      trailing: Text(
        level == 1 ? 'Start' : '${LevelInfo.xpForLevel(level)} XP',
        style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
      ),
    );
  }
}

class _XpRuleRow extends StatelessWidget {
  const _XpRuleRow(this.label, this.xp);

  final String label;
  final String xp;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(child: Text(label, style: textTheme.bodyLarge)),
          Text(
            xp,
            style: textTheme.bodyLarge?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.blue,
            ),
          ),
        ],
      ),
    );
  }
}
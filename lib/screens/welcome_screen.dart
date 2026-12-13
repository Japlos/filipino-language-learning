import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import 'main_shell.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  void _startLearning(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const MainShell()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const _FlagBand(),
            Expanded(
              child: Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const ExcludeSemantics(child: _SunBadge()),
                        const SizedBox(height: 28),
                        Text(
                          'Mag-aral ng Filipino',
                          textAlign: TextAlign.center,
                          style: textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Learn Filipino words, grammar, and pronunciation, '
                          'even without internet.',
                          textAlign: TextAlign.center,
                          style: textTheme.bodyLarge?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Wrap(
                          alignment: WrapAlignment.center,
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Chip(label: Text('Vocabulary')),
                            Chip(label: Text('Grammar')),
                            Chip(label: Text('Quizzes')),
                            Chip(label: Text('Pronunciation')),
                          ],
                        ),
                        const SizedBox(height: 36),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton(
                            onPressed: () => _startLearning(context),
                            child: const Text('Start Learning'),
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Magsimulang Mag-aral',
                          style: textTheme.bodyMedium?.copyWith(
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Thin blue and red band at the top, echoing the flag.
class _FlagBand extends StatelessWidget {
  const _FlagBand();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      height: 8,
      child: Row(
        children: [
          Expanded(child: ColoredBox(color: AppColors.blue)),
          Expanded(child: ColoredBox(color: AppColors.red)),
        ],
      ),
    );
  }
}

/// A sun-yellow disc with a blue book icon.
class _SunBadge extends StatelessWidget {
  const _SunBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(
        color: AppColors.sun,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.blue, width: 4),
      ),
      child: const Icon(
        Icons.menu_book_rounded,
        size: 52,
        color: AppColors.blue,
      ),
    );
  }
}
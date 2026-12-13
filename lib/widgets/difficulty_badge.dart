import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../models/word.dart';

/// Small colored label showing a word's difficulty level.
class DifficultyBadge extends StatelessWidget {
  const DifficultyBadge({super.key, required this.difficulty});

  final Difficulty difficulty;

  Color get _color => switch (difficulty) {
        Difficulty.beginner => const Color(0xFF1F7A45),
        Difficulty.intermediate => AppColors.blue,
        Difficulty.advanced => AppColors.red,
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: _color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        difficulty.label,
        style: TextStyle(
          color: _color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
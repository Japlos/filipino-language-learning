import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../models/word.dart';
import '../providers/vocabulary_provider.dart';
import '../widgets/difficulty_badge.dart';
import 'word_detail_screen.dart';

const Color _completedColor = Color(0xFF1F7A45);

class LessonsScreen extends StatefulWidget {
  const LessonsScreen({super.key});

  @override
  State<LessonsScreen> createState() => _LessonsScreenState();
}

class _LessonsScreenState extends State<LessonsScreen> {
  String? _category;
  Difficulty? _difficulty;
  bool _favoritesOnly = false;
  bool _completedOnly = false;

  void _clearFilters() {
    setState(() {
      _category = null;
      _difficulty = null;
      _favoritesOnly = false;
      _completedOnly = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final vocab = context.watch<VocabularyProvider>();
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Lessons',
                      style: textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Vocabulary: tap a word to learn it.',
                      style: textTheme.bodyLarge?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: _buildContent(vocab)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContent(VocabularyProvider vocab) {
    if (vocab.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (vocab.error != null) {
      return _ErrorView(message: vocab.error!, onRetry: vocab.load);
    }

    final words = vocab.words.where((word) {
      final matchesCategory = _category == null || word.category == _category;
      final matchesLevel = _difficulty == null || word.difficulty == _difficulty;
      final matchesFavorite = !_favoritesOnly || vocab.isFavorite(word.id);
      final matchesCompleted = !_completedOnly || vocab.isCompleted(word.id);
      return matchesCategory &&
          matchesLevel &&
          matchesFavorite &&
          matchesCompleted;
    }).toList();

    // Completed lessons leave the main list. They are found under the
    // "Completed Words" button.
    final active = words.where((word) => !vocab.isCompleted(word.id)).toList();
    final done = words.where((word) => vocab.isCompleted(word.id)).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _categoryRow(vocab),
        const SizedBox(height: 10),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            spacing: 8,
            children: [
              _pill(
                label: 'All levels',
                selected: _difficulty == null,
                onTap: () => setState(() => _difficulty = null),
              ),
              for (final level in Difficulty.values)
                _pill(
                  label: level.label,
                  selected: _difficulty == level,
                  onTap: () => setState(() => _difficulty = level),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Row(
            spacing: 8,
            children: [
              _pill(
                label: 'Favorites',
                icon: const Icon(
                  Icons.favorite,
                  size: 18,
                  color: AppColors.red,
                ),
                selected: _favoritesOnly,
                onTap: () => setState(() => _favoritesOnly = !_favoritesOnly),
              ),
              _pill(
                label: 'Completed Words',
                icon: const Icon(
                  Icons.check_circle_rounded,
                  size: 18,
                  color: _completedColor,
                ),
                selected: _completedOnly,
                onTap: () => setState(() => _completedOnly = !_completedOnly),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          child: Text(
            _completedOnly
                ? '${done.length} completed'
                : '${active.length} to learn · ${done.length} completed',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
          ),
        ),
        Expanded(
          child: words.isEmpty
              ? _EmptyView(
                  message: _completedOnly
                      ? (vocab.completedCount == 0
                          ? 'No completed words yet. Finish a lesson and it '
                              'will appear here.'
                          : 'No completed words match these filters.')
                      : 'No words match these filters.',
                  onClear: _clearFilters,
                )
              : _buildList(vocab, active, done),
        ),
      ],
    );
  }

  /// Category chips. This row scrolls sideways because there are many.
  Widget _categoryRow(VocabularyProvider vocab) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        spacing: 8,
        children: [
          ChoiceChip(
            label: const Text('All'),
            selected: _category == null,
            onSelected: (_) => setState(() => _category = null),
          ),
          for (final category in vocab.categories)
            ChoiceChip(
              label: Text(category),
              selected: _category == category,
              onSelected: (_) => setState(() => _category = category),
            ),
        ],
      ),
    );
  }

  /// An equal-width filter button, for use inside a Row.
  Widget _pill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    Widget? icon,
  }) {
    return Expanded(
      child: _FilterPill(
        label: label,
        selected: selected,
        onTap: onTap,
        icon: icon,
      ),
    );
  }

  Widget _buildList(
    VocabularyProvider vocab,
    List<Word> active,
    List<Word> done,
  ) {
    Widget card(Word word) {
      final completed = vocab.isCompleted(word.id);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: _WordCard(
          word: word,
          isFavorite: vocab.isFavorite(word.id),
          isCompleted: completed,
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => WordDetailScreen(word: word)),
          ),
          onFavorite: () => vocab.toggleFavorite(word.id),
          onUndo: completed
              ? () => vocab.setCompleted(word.id, false)
              : null,
        ),
      );
    }

    // "Completed Words" button: show only the completed words.
    if (_completedOnly) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        children: [for (final word in done) card(word)],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        if (active.isEmpty)
          const Padding(
            padding: EdgeInsets.only(bottom: 10),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(20),
                child: Text(
                  'You have completed every lesson here. Magaling! '
                  'Tap "Completed Words" to review them.',
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ),
        for (final word in active) card(word),
      ],
    );
  }
}

/// A filter button that keeps its label on one line. If the label is too
/// long for the space, it shrinks a little instead of wrapping.
class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Widget? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final labelStyle = Theme.of(context).textTheme.labelLarge?.copyWith(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          color: scheme.onSurface,
        );

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: selected ? scheme.secondaryContainer : Colors.transparent,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: selected ? Colors.transparent : scheme.outlineVariant,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      ?icon,
                      Text(label, style: labelStyle),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WordCard extends StatelessWidget {
  const _WordCard({
    required this.word,
    required this.isFavorite,
    required this.isCompleted,
    required this.onTap,
    required this.onFavorite,
    this.onUndo,
  });

  final Word word;
  final bool isFavorite;
  final bool isCompleted;
  final VoidCallback onTap;
  final VoidCallback onFavorite;

  /// Only set for completed words. Moves the word back to the to-learn list.
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      word.filipino,
                      style: textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.blue,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(word.english, style: textTheme.bodyLarge),
                    const SizedBox(height: 8),
                    Row(
                      spacing: 8,
                      children: [
                        DifficultyBadge(difficulty: word.difficulty),
                        Flexible(
                          child: Text(
                            word.category,
                            overflow: TextOverflow.ellipsis,
                            style: textTheme.bodySmall?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                        ),
                        if (isCompleted)
                          const Tooltip(
                            message: 'Lesson completed',
                            child: Icon(
                              Icons.check_circle_rounded,
                              size: 18,
                              color: _completedColor,
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (onUndo != null)
                    IconButton(
                      onPressed: onUndo,
                      tooltip: 'Mark as not completed',
                      icon: const Icon(
                        Icons.undo_rounded,
                        color: AppColors.textMuted,
                      ),
                    ),
                  IconButton(
                    onPressed: onFavorite,
                    tooltip: isFavorite
                        ? 'Remove from favorites'
                        : 'Add to favorites',
                    icon: Icon(
                      isFavorite ? Icons.favorite : Icons.favorite_border,
                      color: isFavorite ? AppColors.red : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyView extends StatelessWidget {
  const _EmptyView({required this.message, required this.onClear});

  final String message;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded,
                size: 48, color: AppColors.textMuted),
            const SizedBox(height: 12),
            Text(message, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: onClear,
              child: const Text('Clear filters'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.error_outline_rounded,
              size: 48, color: AppColors.red),
          const SizedBox(height: 12),
          Text(message),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('Try again')),
        ],
      ),
    );
  }
}
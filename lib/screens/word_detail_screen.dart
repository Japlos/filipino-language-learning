import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../models/word.dart';
import '../providers/vocabulary_provider.dart';
import '../widgets/difficulty_badge.dart';
import 'flashcards_screen.dart';

const Color _completedColor = Color(0xFF1F7A45);

class WordDetailScreen extends StatefulWidget {
  const WordDetailScreen({super.key, required this.word});

  final Word word;

  @override
  State<WordDetailScreen> createState() => _WordDetailScreenState();
}

class _WordDetailScreenState extends State<WordDetailScreen> {
  Word get word => widget.word;

  @override
  void initState() {
    super.initState();
    // Opening a lesson counts as studying the word.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<VocabularyProvider>().markStudied(word.id);
      }
    });
  }

    /// Marks the lesson completed, closes it, and offers an Undo.
  Future<void> _complete() async {
    final vocab = context.read<VocabularyProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final id = word.id;

    await vocab.setCompleted(id, true);
    if (!mounted) return;

    navigator.pop();
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
                SnackBar(
          content: Text('"${word.filipino}" completed. Magaling!'),
          duration: const Duration(seconds: 3),
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => vocab.setCompleted(id, false),
          ),
        ),
      );
  }

  /// This word first, then the rest of its category.
  void _practice(VocabularyProvider vocab) {
    final deck = <Word>[word];
    for (final other in vocab.words) {
      if (other.category == word.category && other.id != word.id) {
        deck.add(other);
      }
    }

    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => FlashcardsScreen(practiceWords: deck)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final vocab = context.watch<VocabularyProvider>();
    final isFavorite = vocab.isFavorite(word.id);
    final isCompleted = vocab.isCompleted(word.id);

    return Scaffold(
      appBar: AppBar(title: Text(word.category)),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Text(
                        word.filipino,
                        textAlign: TextAlign.center,
                        style: textTheme.headlineLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: AppColors.blue,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        word.pronunciation,
                        style: textTheme.titleMedium?.copyWith(
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        word.syllables.join(' · '),
                        style: textTheme.bodyLarge?.copyWith(
                          color: AppColors.textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      const Padding(
                        padding: EdgeInsets.symmetric(vertical: 16),
                        child: Divider(height: 1),
                      ),
                      Text(
                        word.english,
                        textAlign: TextAlign.center,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 12),
                      DifficultyBadge(difficulty: word.difficulty),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _Section(
                title: 'Definition',
                child: Text(word.definition, style: textTheme.bodyLarge),
              ),
              _Section(
                title: 'Example sentence',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      word.exampleFilipino,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      word.exampleEnglish,
                      style: textTheme.bodyLarge?.copyWith(
                        color: AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (word.usage.isNotEmpty)
              _Section(
                title: 'How to use it',
                child: Text(word.usage, style: textTheme.bodyLarge),
              ),
              if (word.related.isNotEmpty)
                _Section(
                  title: 'Related words',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final other in word.related)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Text.rich(
                            TextSpan(
                              children: [
                                TextSpan(
                                  text: other.filipino,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.blue,
                                  ),
                                ),
                                TextSpan(text: '  ·  ${other.english}'),
                              ],
                            ),
                            style: textTheme.bodyLarge,
                          ),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 8),
              FilledButton.icon(
                style: isCompleted
                    ? FilledButton.styleFrom(backgroundColor: _completedColor)
                    : null,
                                onPressed: isCompleted
                    ? () => context
                        .read<VocabularyProvider>()
                        .setCompleted(word.id, false)
                    : _complete,
                icon: Icon(
                  isCompleted
                      ? Icons.check_circle_rounded
                      : Icons.check_circle_outline_rounded,
                ),
                label: Text(
                  isCompleted ? 'Lesson completed' : 'Mark as completed',
                ),
              ),
              if (isCompleted)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    'Tap again to undo.',
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall?.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: () => _practice(vocab),
                icon: const Icon(Icons.style_rounded),
                label: const Text('Practice with Flashcards'),
              ),
              const SizedBox(height: 10),
              FilledButton.tonalIcon(
                onPressed: () =>
                    context.read<VocabularyProvider>().toggleFavorite(word.id),
                icon: Icon(
                  isFavorite ? Icons.favorite : Icons.favorite_border,
                  color: AppColors.red,
                ),
                label: Text(
                  isFavorite ? 'Saved to favorites' : 'Add to favorites',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SizedBox(
        width: double.infinity,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../data/app_database.dart' show WordStatus;
import '../models/custom_card.dart';
import '../providers/custom_cards_provider.dart';
import '../widgets/card_editor_sheet.dart';
import 'flashcards_screen.dart';

const Color _learnedColor = Color(0xFF1F7A45);

class MyFlashcardsScreen extends StatelessWidget {
  const MyFlashcardsScreen({super.key});

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _add(BuildContext context) async {
    final result = await showCardEditor(context);
    if (result == null || !context.mounted) return;

    final saved = await context
        .read<CustomCardsProvider>()
        .add(result.front, result.back);
    if (!context.mounted) return;
    _toast(context, saved ? 'Flashcard added.' : 'Could not save the flashcard.');
  }

  Future<void> _edit(BuildContext context, CustomCard card) async {
    final result = await showCardEditor(context, existing: card);
    if (result == null || !context.mounted) return;

    final saved = await context
        .read<CustomCardsProvider>()
        .update(card.id, result.front, result.back);
    if (!context.mounted) return;
    _toast(context, saved ? 'Flashcard updated.' : 'Could not save changes.');
  }

  Future<void> _delete(BuildContext context, CustomCard card) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete this flashcard?'),
        content: Text('"${card.front}" will be deleted. This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final deleted = await context.read<CustomCardsProvider>().remove(card.id);
    if (!context.mounted) return;
    _toast(context, deleted ? 'Flashcard deleted.' : 'Could not delete it.');
  }

  @override
  Widget build(BuildContext context) {
    final custom = context.watch<CustomCardsProvider>();
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('My flashcards')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add flashcard'),
      ),
      body: custom.isLoading
          ? const Center(child: CircularProgressIndicator())
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: custom.cards.isEmpty
                    ? _EmptyState(onAdd: () => _add(context))
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 96),
                        children: [
                          Text(
                            '${custom.cards.length} '
                            '${custom.cards.length == 1 ? 'card' : 'cards'}',
                            style: textTheme.bodyMedium?.copyWith(
                              color: AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(height: 12),
                          FilledButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const FlashcardsScreen(
                                  practiceMine: true,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.style_rounded),
                            label: const Text('Practice my cards'),
                          ),
                          const SizedBox(height: 16),
                          for (final card in custom.cards)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _CardTile(
                                card: card,
                                onEdit: () => _edit(context, card),
                                onDelete: () => _delete(context, card),
                              ),
                            ),
                        ],
                      ),
              ),
            ),
    );
  }
}

class _CardTile extends StatelessWidget {
  const _CardTile({
    required this.card,
    required this.onEdit,
    required this.onDelete,
  });

  final CustomCard card;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final learned = card.status == WordStatus.known;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onEdit,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      card.front,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: AppColors.blue,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(card.back, style: textTheme.bodyMedium),
                    if (card.status != null) ...[
                      const SizedBox(height: 8),
                      Row(
                        spacing: 6,
                        children: [
                          Icon(
                            learned
                                ? Icons.check_circle_rounded
                                : Icons.refresh_rounded,
                            size: 16,
                            color: learned
                                ? _learnedColor
                                : AppColors.textMuted,
                          ),
                          Text(
                            learned ? 'Learned' : 'Needs review',
                            style: textTheme.bodySmall?.copyWith(
                              color: learned
                                  ? _learnedColor
                                  : AppColors.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              IconButton(
                onPressed: onEdit,
                tooltip: 'Edit',
                icon: const Icon(
                  Icons.edit_outlined,
                  color: AppColors.textMuted,
                ),
              ),
              IconButton(
                onPressed: onDelete,
                tooltip: 'Delete',
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.red,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.style_outlined,
              size: 56,
              color: AppColors.blue.withValues(alpha: 0.6),
            ),
            const SizedBox(height: 16),
            Text(
              'Make your own flashcards',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Write a term or question on the front and the answer on the '
              'back. Your cards are saved on this phone.',
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge?.copyWith(color: AppColors.textMuted),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add your first flashcard'),
            ),
          ],
        ),
      ),
    );
  }
}
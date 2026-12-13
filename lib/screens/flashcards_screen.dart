import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/theme/app_colors.dart';
import '../data/app_database.dart' show WordStatus;
import '../models/flashcard_data.dart';
import '../models/word.dart';
import '../providers/custom_cards_provider.dart';
import '../providers/vocabulary_provider.dart';
import 'my_flashcards_screen.dart';

enum _Mode { study, review }

class FlashcardsScreen extends StatefulWidget {
  const FlashcardsScreen({
    super.key,
    this.practiceWords,
    this.practiceMine = false,
  });

  /// When set, the screen runs a focused practice session on these words
  /// (opened from a lesson) instead of the normal Study/Review tab.
  final List<Word>? practiceWords;

  /// When true, the screen practices only the student's own cards.
  final bool practiceMine;

  @override
  State<FlashcardsScreen> createState() => _FlashcardsScreenState();
}

class _FlashcardsScreenState extends State<FlashcardsScreen> {
  _Mode _mode = _Mode.study;
  String? _category;

  // The deck is a snapshot taken when a round starts, so cards don't shift
  // around while the student is marking them.
  List<CardData>? _deck;
  int _index = 0;
  bool _flipped = false;
  int _knownThisRound = 0;
  int _reviewThisRound = 0;
  int _seenRevision = -1;

  bool get _isPractice => widget.practiceWords != null || widget.practiceMine;

  String? _statusOf(
    CardData card,
    VocabularyProvider vocab,
    CustomCardsProvider custom,
  ) {
    final id = card.customId;
    return id == null ? vocab.statusOf(card.key) : custom.statusOf(id);
  }

  List<CardData> _buildDeck(
    VocabularyProvider vocab,
    CustomCardsProvider custom,
  ) {
    if (widget.practiceMine) {
      return [for (final card in custom.cards) CardData.fromCustom(card)]
        ..shuffle();
    }

    final practice = widget.practiceWords;
    if (practice != null) {
      return [for (final word in practice) CardData.fromWord(word)];
    }

    final all = [
      for (final word in vocab.words) CardData.fromWord(word),
      for (final card in custom.cards) CardData.fromCustom(card),
    ];

    return all.where((card) {
      if (_category != null && card.category != _category) return false;
      final status = _statusOf(card, vocab, custom);
      return _mode == _Mode.study
          ? status != WordStatus.known
          : status == WordStatus.known;
    }).toList()
      ..shuffle();
  }

  void _restart() {
    setState(() {
      _deck = null;
      _index = 0;
      _flipped = false;
      _knownThisRound = 0;
      _reviewThisRound = 0;
    });
  }

  Future<void> _mark(
    VocabularyProvider vocab,
    CustomCardsProvider custom,
    CardData card,
    String status,
  ) async {
    final customId = card.customId;
    if (customId != null) {
      await custom.setStatus(customId, status);
    } else {
      await vocab.setStatus(card.key, status);
    }
    if (!mounted) return;
    setState(() {
      if (status == WordStatus.known) {
        _knownThisRound++;
      } else {
        _reviewThisRound++;
      }
      _index++;
      _flipped = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final vocab = context.watch<VocabularyProvider>();
    final custom = context.watch<CustomCardsProvider>();
    final textTheme = Theme.of(context).textTheme;

    // When the student adds, edits or deletes one of their own cards, the
    // deck is rebuilt so it always matches what they saved.
    if (widget.practiceWords == null &&
        _seenRevision != custom.contentRevision) {
      _seenRevision = custom.contentRevision;
      _deck = null;
      _index = 0;
      _flipped = false;
      _knownThisRound = 0;
      _reviewThisRound = 0;
      if (_category == customCategory && custom.cards.isEmpty) {
        _category = null;
      }
    }

    final total = vocab.words.length + custom.cards.length;
    final learned = vocab.knownCount + custom.knownCount;

    final content = SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              if (!_isPractice) ...[
                Text(
                  'Flashcards',
                  style: textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  vocab.isLoading || vocab.error != null
                      ? 'Practice your vocabulary.'
                      : '$learned learned · ${total - learned} to go',
                  style: textTheme.bodyLarge?.copyWith(
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                _MyCardsEntry(
                  count: custom.cards.length,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const MyFlashcardsScreen(),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              ..._buildBody(context, vocab, custom),
            ],
          ),
        ),
      ),
    );

    if (_isPractice) {
      return Scaffold(
        appBar: AppBar(
          title: Text(
            widget.practiceMine ? 'My flashcards' : 'Practice with Flashcards',
          ),
        ),
        body: content,
      );
    }
    return content;
  }

  List<Widget> _buildControls(
    VocabularyProvider vocab,
    CustomCardsProvider custom,
  ) {
    return [
      SizedBox(
        width: double.infinity,
        child: SegmentedButton<_Mode>(
          segments: const [
            ButtonSegment(value: _Mode.study, label: Text('Study')),
            ButtonSegment(value: _Mode.review, label: Text('Review learned')),
          ],
          selected: {_mode},
          onSelectionChanged: (selection) {
            _mode = selection.first;
            _restart();
          },
        ),
      ),
      const SizedBox(height: 12),
      SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: 8,
          children: [
            ChoiceChip(
              label: const Text('All'),
              selected: _category == null,
              onSelected: (_) {
                _category = null;
                _restart();
              },
            ),
            for (final category in vocab.categories)
              ChoiceChip(
                label: Text(category),
                selected: _category == category,
                onSelected: (_) {
                  _category = category;
                  _restart();
                },
              ),
            if (custom.cards.isNotEmpty)
              ChoiceChip(
                label: const Text(customCategory),
                selected: _category == customCategory,
                onSelected: (_) {
                  _category = customCategory;
                  _restart();
                },
              ),
          ],
        ),
      ),
      const SizedBox(height: 20),
    ];
  }

  List<Widget> _buildBody(
    BuildContext context,
    VocabularyProvider vocab,
    CustomCardsProvider custom,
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

    final deck = _deck ??= _buildDeck(vocab, custom);

    return [
      if (!_isPractice) ..._buildControls(vocab, custom),
      if (deck.isEmpty)
        _MessageCard(
          icon: _mode == _Mode.study
              ? Icons.celebration_rounded
              : Icons.style_outlined,
          text: _isPractice
              ? 'There are no cards to practice yet.'
              : _mode == _Mode.study
                  ? 'You have learned every card here. Magaling! '
                      'Switch to "Review learned" to practice them again.'
                  : 'No learned cards here yet. Mark cards as "Know It" in '
                      'Study mode and they will show up here.',
        )
      else if (_index >= deck.length)
        _SummaryCard(
          known: _knownThisRound,
          review: _reviewThisRound,
          restartLabel: _isPractice || _reviewThisRound > 0
              ? 'Practice again'
              : 'Start new round',
          onRestart: _restart,
          onDone: _isPractice ? () => Navigator.of(context).pop() : null,
        )
      else
        ..._buildCard(vocab, custom, deck),
    ];
  }

  List<Widget> _buildCard(
    VocabularyProvider vocab,
    CustomCardsProvider custom,
    List<CardData> deck,
  ) {
    final card = deck[_index];
    final textTheme = Theme.of(context).textTheme;

    return [
      Row(
        children: [
          Text(
            'Card ${_index + 1} of ${deck.length}',
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
          const Spacer(),
          Text(
            card.category,
            style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
      const SizedBox(height: 8),
      ClipRRect(
        borderRadius: BorderRadius.circular(8),
        child: LinearProgressIndicator(
          value: _index / deck.length,
          minHeight: 8,
          backgroundColor: AppColors.blue.withValues(alpha: 0.1),
          color: AppColors.blue,
        ),
      ),
      const SizedBox(height: 16),
      Card(
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() => _flipped = !_flipped),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 300),
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              child: _flipped
                  ? _CardBack(key: const ValueKey('back'), card: card)
                  : _CardFront(key: const ValueKey('front'), card: card),
            ),
          ),
        ),
      ),
      const SizedBox(height: 12),
      Text(
        _flipped
            ? 'How well did you know it?'
            : 'Tap the card to see the answer.',
        textAlign: TextAlign.center,
        style: textTheme.bodyMedium?.copyWith(color: AppColors.textMuted),
      ),
      const SizedBox(height: 12),
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: OutlinedButton.icon(
              onPressed: _flipped
                  ? () => _mark(vocab, custom, card, WordStatus.review)
                  : null,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Review Again'),
            ),
          ),
          Expanded(
            child: FilledButton.icon(
              onPressed: _flipped
                  ? () => _mark(vocab, custom, card, WordStatus.known)
                  : null,
              icon: const Icon(Icons.check_rounded),
              label: const Text('Know It'),
            ),
          ),
        ],
      ),
    ];
  }
}

/// The "My flashcards" entry at the top of the Flashcards tab.
class _MyCardsEntry extends StatelessWidget {
  const _MyCardsEntry({required this.count, required this.onTap});

  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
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
                child: const Icon(Icons.edit_note_rounded,
                    color: AppColors.blue),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'My flashcards',
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      count == 0
                          ? 'Create your own flashcards'
                          : '$count ${count == 1 ? 'card' : 'cards'} · '
                              'add, edit or delete',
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

class _CardFront extends StatelessWidget {
  const _CardFront({super.key, required this.card});

  final CardData card;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              card.front,
              textAlign: TextAlign.center,
              style: (card.isCustom
                      ? textTheme.headlineSmall
                      : textTheme.displaySmall)
                  ?.copyWith(
                fontWeight: FontWeight.w800,
                color: AppColors.blue,
              ),
            ),
            if (card.pronunciation.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                card.pronunciation,
                style: textTheme.titleMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
                        const SizedBox(height: 24),
            const Icon(Icons.touch_app_outlined, color: AppColors.textMuted),
          ],
        ),
      ),
    );
  }
}

class _CardBack extends StatelessWidget {
  const _CardBack({super.key, required this.card});

  final CardData card;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              card.back,
              textAlign: TextAlign.center,
              style: (card.isCustom
                      ? textTheme.headlineSmall
                      : textTheme.headlineMedium)
                  ?.copyWith(fontWeight: FontWeight.w800),
            ),
            if (card.detail.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                card.detail,
                textAlign: TextAlign.center,
                style: textTheme.bodyLarge,
              ),
            ],
            if (card.example.isNotEmpty) ...[
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Divider(height: 1),
              ),
              Text(
                card.example,
                textAlign: TextAlign.center,
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.blue,
                ),
              ),
              const SizedBox(height: 4),
              
              const SizedBox(height: 4),
              Text(
                card.exampleEnglish,
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            Icon(icon, size: 48, color: AppColors.blue),
            const SizedBox(height: 12),
            Text(text, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({
    required this.known,
    required this.review,
    required this.restartLabel,
    required this.onRestart,
    this.onDone,
  });

  final int known;
  final int review;
  final String restartLabel;
  final VoidCallback onRestart;

  /// Shown as "Back" when practicing from a lesson or from My flashcards.
  final VoidCallback? onDone;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          children: [
            const Icon(Icons.emoji_events_rounded,
                size: 56, color: AppColors.sun),
            const SizedBox(height: 12),
            Text(
              'Round complete. Magaling!',
              textAlign: TextAlign.center,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            Text('Know It: $known', style: textTheme.bodyLarge),
            Text('Review Again: $review', style: textTheme.bodyLarge),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: onRestart,
                child: Text(restartLabel),
              ),
            ),
            if (onDone != null) ...[
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton(
                  onPressed: onDone,
                  child: const Text('Back'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
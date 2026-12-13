import 'custom_card.dart';
import 'word.dart';

/// The label used for the student's own cards.
const String customCategory = 'My cards';

/// One flashcard as shown on screen, whether it comes from the vocabulary or
/// was made by the student.
class CardData {
  const CardData({
    required this.key,
    required this.front,
    required this.back,
    required this.category,
    this.pronunciation = '',
    this.detail = '',
    this.example = '',
    this.exampleEnglish = '',
    this.customId,
  });

  factory CardData.fromWord(Word word) => CardData(
        key: word.id,
        front: word.filipino,
        pronunciation: word.pronunciation,
        back: word.english,
        detail: word.definition,
        example: word.exampleFilipino,
        exampleEnglish: word.exampleEnglish,
        category: word.category,
      );

  factory CardData.fromCustom(CustomCard card) => CardData(
        key: 'c${card.id}',
        front: card.front,
        back: card.back,
        category: customCategory,
        customId: card.id,
      );

  /// Unique within the deck: the word id, or 'c' plus the card number.
  final String key;
  final String front;
  final String pronunciation;
  final String back;
  final String detail;
  final String example;
  final String exampleEnglish;
  final String category;

  /// Set only for the student's own cards.
  final int? customId;

  bool get isCustom => customId != null;

  /// Pronunciation buttons only make sense for Filipino vocabulary words.
  bool get canSpeak => !isCustom;
}
enum Difficulty { beginner, intermediate, advanced }

/// A Filipino word related to a lesson word (similar meaning, same topic,
/// or commonly used with it), shown with its English meaning.
class RelatedWord {
  const RelatedWord({required this.filipino, required this.english});

  final String filipino;
  final String english;

  factory RelatedWord.fromJson(Map<String, dynamic> json) {
    return RelatedWord(
      filipino: json['filipino'] as String,
      english: json['english'] as String,
    );
  }
}

/// One Filipino vocabulary word, loaded from the JSON content files.
class Word {
  const Word({
    required this.id,
    required this.filipino,
    required this.english,
    required this.definition,
    required this.exampleFilipino,
    required this.exampleEnglish,
    required this.pronunciation,
    required this.syllables,
    required this.usage,
    required this.related,
    required this.category,
    required this.difficulty,
  });

  final String id;
  final String filipino;
  final String english;
  final String definition;
  final String exampleFilipino;
  final String exampleEnglish;
  final String pronunciation;
  final List<String> syllables;

  /// When and how to use the word.
  final String usage;

  /// Related Filipino words, if any.
  final List<RelatedWord> related;
  final String category;
  final Difficulty difficulty;

  factory Word.fromJson(Map<String, dynamic> json) {
    return Word(
      id: json['id'] as String,
      filipino: json['filipino'] as String,
      english: json['english'] as String,
      definition: json['definition'] as String,
      exampleFilipino: json['exampleFilipino'] as String,
      exampleEnglish: json['exampleEnglish'] as String,
      pronunciation: json['pronunciation'] as String,
      syllables: (json['syllables'] as List).cast<String>(),
      usage: (json['usage'] as String?) ?? '',
      related: [
        for (final item in (json['related'] as List? ?? const []))
          RelatedWord.fromJson(item as Map<String, dynamic>),
      ],
      category: json['category'] as String,
      difficulty: Difficulty.values.byName(json['difficulty'] as String),
    );
  }
}

extension DifficultyLabel on Difficulty {
  String get label => switch (this) {
        Difficulty.beginner => 'Beginner',
        Difficulty.intermediate => 'Intermediate',
        Difficulty.advanced => 'Advanced',
      };
}
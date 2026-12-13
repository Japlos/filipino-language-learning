import 'package:flutter/foundation.dart';

import '../data/app_database.dart';
import '../data/content_repository.dart';
import '../models/word.dart';

class VocabularyProvider extends ChangeNotifier {
  VocabularyProvider({ContentRepository? content, AppDatabase? database})
      : _content = content ?? ContentRepository(),
        _database = database ?? AppDatabase.instance;

  final ContentRepository _content;
  final AppDatabase _database;

  List<Word> _words = [];
  Set<String> _favoriteIds = {};
  Map<String, String> _statuses = {};
  Set<String> _studiedIds = {};
  Set<String> _completedIds = {};
  bool _loading = true;
  String? _error;

  List<Word> get words => _words;
  bool get isLoading => _loading;
  String? get error => _error;

  /// Category names in the order they first appear in the content.
  List<String> get categories =>
      _words.map((word) => word.category).toSet().toList();

  bool isFavorite(String wordId) => _favoriteIds.contains(wordId);

  /// 'known', 'review', or null if the student hasn't practiced the word
  /// with flashcards yet.
  String? statusOf(String wordId) => _statuses[wordId];

  int get knownCount =>
      _statuses.values.where((status) => status == WordStatus.known).length;

  /// True once the student has opened the lesson or practiced it with
  /// flashcards.
  bool isStudied(String wordId) =>
      _studiedIds.contains(wordId) || _statuses.containsKey(wordId);

  bool isCompleted(String wordId) => _completedIds.contains(wordId);

  int get studiedCount => _words.where((word) => isStudied(word.id)).length;
  int get completedCount => _completedIds.length;

 
  Future<void> load() async {
    _loading = true;
    _error = null;
    notifyListeners();

    try {
      _words = await _content.loadWords();
      _favoriteIds = await _database.getFavoriteIds();
      _statuses = await _database.getWordStatuses();
      final lessons = await _database.getLessonProgress();
      _studiedIds = lessons.studied;
      _completedIds = lessons.completed;
    } catch (error) {
      debugPrint('Failed to load vocabulary: $error');
      _error = 'Could not load the lessons.';
    }

    _loading = false;
    notifyListeners();
  }

  Future<void> toggleFavorite(String wordId) async {
    try {
      final nowFavorite = await _database.toggleFavorite(wordId);
      if (nowFavorite) {
        _favoriteIds.add(wordId);
      } else {
        _favoriteIds.remove(wordId);
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to update favorite: $error');
    }
  }

  Future<void> setStatus(String wordId, String status) async {
    try {
      await _database.setWordStatus(wordId, status);
      _statuses[wordId] = status;
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to save word status: $error');
    }
  }

  Future<void> markStudied(String wordId) async {
    if (_studiedIds.contains(wordId)) return;
    try {
      await _database.markLessonStudied(wordId);
      _studiedIds.add(wordId);
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to save studied lesson: $error');
    }
  }

  Future<void> setCompleted(String wordId, bool completed) async {
    try {
      await _database.setLessonCompleted(wordId, completed);
      _studiedIds.add(wordId);
      if (completed) {
        _completedIds.add(wordId);
      } else {
        _completedIds.remove(wordId);
      }
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to save lesson completion: $error');
    }
  }
}
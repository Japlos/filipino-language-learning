import 'package:flutter/foundation.dart';

import '../data/app_database.dart';
import '../models/custom_card.dart';

/// The student's own flashcards.
class CustomCardsProvider extends ChangeNotifier {
  CustomCardsProvider({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  List<CustomCard> _cards = [];
  bool _loading = true;
  int _contentRevision = 0;

  /// Newest first.
  List<CustomCard> get cards => _cards;
  bool get isLoading => _loading;

  /// Goes up whenever a card is added, edited or deleted (not when it is
  /// only marked Know It / Review Again), so decks know when to rebuild.
  int get contentRevision => _contentRevision;

  int get knownCount =>
      _cards.where((card) => card.status == WordStatus.known).length;

  String? statusOf(int id) {
    for (final card in _cards) {
      if (card.id == id) return card.status;
    }
    return null;
  }

  Future<void> load() async {
    try {
      _cards = await _database.getCustomCards();
      _contentRevision++;
    } catch (error) {
      debugPrint('Failed to load your flashcards: $error');
    }
    _loading = false;
    notifyListeners();
  }

  /// Each of these returns false if saving failed.
  Future<bool> add(String front, String back) async {
    try {
      await _database.addCustomCard(front: front, back: back);
      await load();
      return true;
    } catch (error) {
      debugPrint('Failed to add flashcard: $error');
      return false;
    }
  }

  Future<bool> update(int id, String front, String back) async {
    try {
      await _database.updateCustomCard(id: id, front: front, back: back);
      await load();
      return true;
    } catch (error) {
      debugPrint('Failed to update flashcard: $error');
      return false;
    }
  }

  Future<bool> remove(int id) async {
    try {
      await _database.deleteCustomCard(id);
      await load();
      return true;
    } catch (error) {
      debugPrint('Failed to delete flashcard: $error');
      return false;
    }
  }

  Future<void> setStatus(int id, String status) async {
    try {
      await _database.setCustomCardStatus(id, status);
      _cards = [
        for (final card in _cards)
          card.id == id
              ? CustomCard(
                  id: card.id,
                  front: card.front,
                  back: card.back,
                  status: status,
                )
              : card,
      ];
      notifyListeners();
    } catch (error) {
      debugPrint('Failed to save flashcard progress: $error');
    }
  }
}
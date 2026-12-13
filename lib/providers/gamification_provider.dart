import 'package:flutter/foundation.dart';

import '../core/day_utils.dart';
import '../data/app_database.dart';
import '../models/gamification.dart';
import 'activity_provider.dart';

/// XP, levels, badges and the daily challenge.
///
/// Everything is worked out from the student's saved progress, so it can
/// never get out of step with it. Whenever lessons, flashcards or quizzes
/// change, [onSourcesChanged] re-checks and adds anything newly earned.
class GamificationProvider extends ChangeNotifier {
  GamificationProvider({AppDatabase? database})
      : _database = database ?? AppDatabase.instance;

  final AppDatabase _database;

  int _totalXp = 0;
  Set<String> _badgeIds = {};
  ChallengeProgress? _challenge;
  int _totalWords = 0;

  bool _ready = false;
  bool _syncing = false;
  bool _syncAgain = false;
  Reward? _pending;

  int get totalXp => _totalXp;
  int get level => LevelInfo.levelForXp(_totalXp);
  String get levelTitle => LevelInfo.titleFor(level);
  int get xpIntoLevel => _totalXp - LevelInfo.xpForLevel(level);
  int get xpForNextLevel =>
      LevelInfo.xpForLevel(level + 1) - LevelInfo.xpForLevel(level);
  double get levelProgress => xpForNextLevel == 0
      ? 0
      : (xpIntoLevel / xpForNextLevel).clamp(0.0, 1.0).toDouble();

  Set<String> get unlockedBadgeIds => _badgeIds;
  ChallengeProgress? get challenge => _challenge;

  /// The first run only catches up on what was already earned, quietly.
  Future<void> load() => _sync();

  /// Called whenever lessons, flashcards or quizzes may have changed.
  void onSourcesChanged({required int totalWords}) {
    _totalWords = totalWords;
    _sync();
  }

  /// Hands over (once) what the student has just earned, to be celebrated.
  Reward? takePending() {
    final reward = _pending;
    _pending = null;
    return reward;
  }

  Future<void> _sync() async {
    if (_syncing) {
      _syncAgain = true;
      return;
    }
    _syncing = true;
    try {
      do {
        _syncAgain = false;
        await _syncOnce(silent: !_ready);
        _ready = true;
      } while (_syncAgain);
    } catch (error) {
      debugPrint('Failed to update rewards: $error');
    } finally {
      _syncing = false;
    }
  }

  Future<void> _syncOnce({required bool silent}) async {
    final xpBefore = _totalXp;
    final levelBefore = level;

    await _database.syncXp(dailyGoal: ActivityProvider.dailyGoal);

    final today = dayKey(DateTime.now());
    var counts = await _database.getLearningCounts(today: today);

    // Today's challenge: chosen once per day, then kept for the whole day.
    var challengeId = await _database.getChallengeId(today);
    if (challengeId == null && _totalWords > 0) {
      challengeId = _pickChallenge(counts);
      await _database.setChallengeId(today, challengeId);
    }

    ChallengeProgress? challenge;
    String? challengeDoneTitle;
    final def = challengeId == null ? null : challengeById(challengeId);
    if (def != null) {
      challenge = ChallengeProgress(def, _progressFor(def, counts));
      if (challenge.done) {
        final justDone = await _database.awardXp(
          eventKey: 'challenge:$today',
          kind: 'challenge',
          xp: XpRules.dailyChallenge,
        );
        if (justDone) {
          challengeDoneTitle = def.title;
          counts = await _database.getLearningCounts(today: today);
        }
      }
    }

    final totalXp = await _database.getTotalXp();
    final newLevel = LevelInfo.levelForXp(totalXp);
    final streak = streakFrom(await _database.getActivityByDay());

    final stats = LearningStats(
      lessonsCompleted: counts.lessonsCompleted,
      wordsLearned: counts.wordsLearned,
      quizzesTaken: counts.quizzesTaken,
      perfectQuizzes: counts.perfectQuizzes,
      goalDays: counts.goalDays,
      challengesDone: counts.challengesDone,
      streakDays: streak,
      level: newLevel,
      totalWords: _totalWords,
    );

    final unlocked = await _database.getUnlockedBadgeIds();
    final newBadges = <BadgeDef>[];
    for (final badge in allBadges) {
      if (!unlocked.contains(badge.id) && badge.isEarned(stats)) {
        await _database.unlockBadge(badge.id);
        unlocked.add(badge.id);
        newBadges.add(badge);
      }
    }

    _totalXp = totalXp;
    _badgeIds = unlocked;
    _challenge = challenge;

    if (!silent) {
      final gained = totalXp - xpBefore;
      final leveledUp = newLevel > levelBefore;
      if (gained > 0 || newBadges.isNotEmpty || leveledUp) {
        final reward = Reward(
          xp: gained,
          newLevel: leveledUp ? newLevel : null,
          badges: newBadges,
          challengeTitle: challengeDoneTitle,
        );
        _pending = _pending?.merge(reward) ?? reward;
      }
    }

    notifyListeners();
  }

  /// Picks today's challenge from the ones that can still be done.
  String _pickChallenge(LearningCounts counts) {
    final lessonsLeft = _totalWords - counts.lessonsCompleted;
    final wordsLeft = _totalWords - counts.wordsLearned;

    final possible = [
      for (final challenge in allChallenges)
        if (switch (challenge.kind) {
          ChallengeKind.lessons => lessonsLeft >= challenge.target,
          ChallengeKind.known => wordsLeft >= challenge.target,
          _ => true,
        })
          challenge,
    ];

    final pool = possible.isEmpty ? allChallenges : possible;
    final dayNumber = DateTime.now().difference(DateTime(2024)).inDays;
    return pool[dayNumber % pool.length].id;
  }

  int _progressFor(ChallengeDef def, LearningCounts counts) {
    return switch (def.kind) {
      ChallengeKind.lessons => counts.todayLessons,
      ChallengeKind.known => counts.todayKnown,
      ChallengeKind.quizzes => counts.todayQuizzes,
      ChallengeKind.quizScore => counts.todayBestQuizPercent >= 80 ? 1 : 0,
      ChallengeKind.flashcards => counts.todayFlashcards,
    };
  }
}
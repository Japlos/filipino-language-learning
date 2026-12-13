import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/theme/app_theme.dart';
import 'providers/activity_provider.dart';
import 'providers/gamification_provider.dart';
import 'providers/progress_provider.dart';
import 'providers/vocabulary_provider.dart';
import 'screens/welcome_screen.dart';
import 'widgets/celebration_host.dart';
import 'providers/custom_cards_provider.dart';

void main() {
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => VocabularyProvider()..load()),
        ChangeNotifierProvider(create: (_) => ProgressProvider()..load()),
        ChangeNotifierProvider(create: (_) => ActivityProvider()..load()),
        ChangeNotifierProvider(create: (_) => CustomCardsProvider()..load()),
        // Re-checks XP, badges and the daily challenge whenever lessons,
        // flashcards or quizzes change.
        ChangeNotifierProxyProvider2<VocabularyProvider, ProgressProvider,
            GamificationProvider>(
          create: (_) => GamificationProvider()..load(),
          update: (_, vocab, progress, previous) {
            final game = previous ?? GamificationProvider();
            game.onSourcesChanged(totalWords: vocab.words.length);
            return game;
          },
        ),
      ],
      child: const FilipinoApp(),
    ),
  );
}

class FilipinoApp extends StatelessWidget {
  const FilipinoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SalinTuro',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      navigatorKey: rootNavigatorKey,
      builder: (context, child) =>
          CelebrationHost(child: child ?? const SizedBox.shrink()),
      home: const WelcomeScreen(),
    );
  }
}
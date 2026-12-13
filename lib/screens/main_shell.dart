import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/app_tab.dart';
import '../providers/activity_provider.dart';
import 'flashcards_screen.dart';
import 'home_screen.dart';
import 'lessons_screen.dart';
import 'progress_screen.dart';
import 'quiz_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _Destination {
  const _Destination(this.label, this.icon, this.selectedIcon);

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _MainShellState extends State<MainShell> {
  int _index = AppTab.home;

  static const List<_Destination> _destinations = [
    _Destination('Home', Icons.home_outlined, Icons.home_rounded),
    _Destination('Lessons', Icons.menu_book_outlined, Icons.menu_book_rounded),
    _Destination('Flashcards', Icons.style_outlined, Icons.style_rounded),
    _Destination('Quiz', Icons.quiz_outlined, Icons.quiz_rounded),
    _Destination('Progress', Icons.bar_chart_rounded, Icons.bar_chart_rounded),
  ];

  void _select(int index) {
    setState(() => _index = index);
    if (index == AppTab.home) {
      // Pick up anything done on the other tabs.
      context.read<ActivityProvider>().load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 600;

    final pages = [
      HomeScreen(onNavigate: _select),
      const LessonsScreen(),
      const FlashcardsScreen(),
      QuizScreen(isActive: _index == AppTab.quiz),
      const ProgressScreen(),
    ];

    // IndexedStack keeps each tab's state when switching between tabs.
    final body = IndexedStack(index: _index, children: pages);

    if (isWide) {
      return Scaffold(
        body: SafeArea(
          child: Row(
            children: [
              NavigationRail(
                selectedIndex: _index,
                onDestinationSelected: _select,
                labelType: NavigationRailLabelType.all,
                destinations: [
                  for (final d in _destinations)
                    NavigationRailDestination(
                      icon: Icon(d.icon),
                      selectedIcon: Icon(d.selectedIcon),
                      label: Text(d.label),
                    ),
                ],
              ),
              const VerticalDivider(width: 1),
              Expanded(child: body),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: body,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: _select,
        destinations: [
          for (final d in _destinations)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
            ),
        ],
      ),
    );
  }
}
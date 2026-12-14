import 'package:flutter/material.dart';
import '../data/app_repository.dart';
import 'home_page.dart';
import 'routine_page.dart';
import 'settings_page.dart';
import 'timer_page.dart';
import 'tracker_page.dart';

/// নিচের মেনুবার। প্রতিটি ট্যাব আলাদা পেজ।
class HomeShell extends StatefulWidget {
  final AppRepository repo;
  final VoidCallback onChanged;

  const HomeShell({super.key, required this.repo, required this.onChanged});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: [
          HomePage(repo: repo),
          RoutinePage(repo: repo, onChanged: widget.onChanged),
          TrackerPage(repo: repo, onChanged: widget.onChanged),
          TimerPage(repo: repo, onChanged: widget.onChanged),
          SettingsPage(repo: repo, onChanged: widget.onChanged),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.dashboard_outlined), selectedIcon: Icon(Icons.dashboard), label: 'Home'),
          NavigationDestination(icon: Icon(Icons.grid_on_outlined), selectedIcon: Icon(Icons.grid_on), label: 'Routine'),
          NavigationDestination(icon: Icon(Icons.checklist_outlined), selectedIcon: Icon(Icons.checklist), label: 'Tracker'),
          NavigationDestination(icon: Icon(Icons.timer_outlined), selectedIcon: Icon(Icons.timer), label: 'Timer'),
          NavigationDestination(icon: Icon(Icons.settings_outlined), selectedIcon: Icon(Icons.settings), label: 'Settings'),
        ],
      ),
    );
  }
}

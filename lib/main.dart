import 'package:flutter/material.dart';
import 'core/permissions.dart';
import 'core/theme.dart';
import 'data/app_repository.dart';
import 'screens/home_shell.dart';
import 'services/notifications.dart';

void main() {
  runApp(const StudyPlannerApp());
}

class StudyPlannerApp extends StatefulWidget {
  const StudyPlannerApp({super.key});

  @override
  State<StudyPlannerApp> createState() => _StudyPlannerAppState();
}

class _StudyPlannerAppState extends State<StudyPlannerApp> {
  final AppRepository _repo = AppRepository();
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      await requestStoragePermission();
      await _repo.load();
      await Notif.init();
      await Notif.showReminderIfNeeded(_repo);
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _ready = true);
  }

  void _refresh() => setState(() {});

  Widget _home() {
    if (!_ready) {
      return const Scaffold(
        backgroundColor: kBg,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null) {
      return Scaffold(
        backgroundColor: kBg,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              'Storage access is needed to save your data.\n'
              'Allow storage permission, then reopen the app.\n\n$_error',
              textAlign: TextAlign.center,
              style: const TextStyle(color: kText),
            ),
          ),
        ),
      );
    }
    return HomeShell(repo: _repo, onChanged: _refresh);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Study Planner',
      debugShowCheckedModeBanner: false,
      theme: buildLightTheme(),
      darkTheme: buildDarkTheme(),
      themeMode: _repo.settings.darkTheme ? ThemeMode.dark : ThemeMode.light,
      home: _home(),
    );
  }
}

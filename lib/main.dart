import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'core/permissions.dart';
import 'core/theme.dart';
import 'data/app_repository.dart';
import 'data/storage.dart';
import 'screens/home_shell.dart';
import 'services/notifications.dart';

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    FlutterError.onError = (details) {
      _logCrash('FlutterError', details.exceptionAsString(), details.stack);
    };
    runApp(const StudyPlannerApp());
  }, (error, stack) {
    _logCrash('Uncaught', error.toString(), stack);
  });
}

/// অ্যাপ crash করলে কারণ ফাইলে লেখা হয়: Documents/StudyPlanner/crash_log.txt
/// File manager দিয়ে খুলে দেখা যাবে। নিজে কখনো crash না করে।
void _logCrash(String where, String message, StackTrace? stack) {
  try {
    final file = File('$kDataFolder/crash_log.txt');
    file.parent.createSync(recursive: true);
    file.writeAsStringSync(
      '${DateTime.now()} [$where] $message\n${stack ?? ''}\n\n',
      mode: FileMode.append,
      flush: true,
    );
  } catch (_) {}
}

enum _Stage { checking, needAccess, error, ready }

class StudyPlannerApp extends StatefulWidget {
  const StudyPlannerApp({super.key});

  @override
  State<StudyPlannerApp> createState() => _StudyPlannerAppState();
}

class _StudyPlannerAppState extends State<StudyPlannerApp>
    with WidgetsBindingObserver {
  final AppRepository _repo = AppRepository();
  // থিম একবার তৈরি হয়, প্রতিটি রিবিল্ডে নতুন করে তৈরি হয় না (ল্যাগ কমে)।
  final ThemeData _dark = buildDarkTheme();
  final GlobalKey<ScaffoldMessengerState> _messenger =
      GlobalKey<ScaffoldMessengerState>();
  _Stage _stage = _Stage.checking;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// সেটিংস থেকে ফিরে এলে আবার যাচাই করা হয়।
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _stage == _Stage.needAccess) {
      _start();
    }
    // অ্যাপ ব্যাকগ্রাউন্ডে যাওয়ার বা বন্ধ হওয়ার আগে সব ডেটা আরেকবার সেভ।
    if (_stage == _Stage.ready &&
        (state == AppLifecycleState.paused ||
            state == AppLifecycleState.inactive ||
            state == AppLifecycleState.detached)) {
      _repo.saveAll();
    }
  }

  Future<void> _start() async {
    if (_busy) return;
    _busy = true;
    if (mounted) setState(() => _stage = _Stage.checking);
    try {
      if (!await hasStorageAccess()) {
        if (mounted) setState(() => _stage = _Stage.needAccess);
        return;
      }
      await _repo.load();
      _error = null;
      if (mounted) setState(() => _stage = _Stage.ready);
      final message = _repo.warnings.isNotEmpty
          ? 'Some data could not be read (${_repo.warnings.join(', ')}). '
              'A backup was kept in Documents/StudyPlanner. Those files are protected from overwrite.'
          : (_repo.restored ? 'Previous data restored from Documents/StudyPlanner' : null);
      final notice = Storage.usingFallback
          ? 'Data folder unavailable. Using app storage, which is deleted on uninstall. Allow "All files access" to fix.'
          : message;
      if (notice != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _messenger.currentState?.showSnackBar(SnackBar(content: Text(notice)));
        });
      }
      await _startNotifications();
    } catch (e) {
      _error = e.toString();
      if (mounted) setState(() => _stage = _Stage.error);
    } finally {
      _busy = false;
    }
  }

  /// নোটিফিকেশন ব্যর্থ হলেও অ্যাপ চালু থাকবে।
  Future<void> _startNotifications() async {
    try {
      await Notif.init();
      await Notif.syncAll(_repo);
    } catch (_) {}
  }

  Future<void> _grant() async {
    await requestStorageAccess();
    await _start();
  }

  void _refresh() => setState(() {});

  Widget _gate(String title, String body, List<Widget> actions) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style: const TextStyle(
                        color: kText, fontSize: 20, fontWeight: FontWeight.w600)),
                const SizedBox(height: 12),
                Text(body,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: kMuted, height: 1.5)),
                const SizedBox(height: 24),
                ...actions,
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _home() {
    switch (_stage) {
      case _Stage.checking:
        return const Scaffold(
          backgroundColor: kBg,
          body: Center(child: CircularProgressIndicator()),
        );
      case _Stage.needAccess:
        return _gate(
          'Storage access needed',
          'Study Planner saves your data in Documents/StudyPlanner, so it stays '
              'even after the app is uninstalled.\n\n'
              'Tap "Allow access". On Android 11 or newer, turn on '
              '"Allow access to manage all files".',
          [
            FilledButton(onPressed: _grant, child: const Text('Allow access')),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: openAccessSettings,
              child: const Text('Open app settings'),
            ),
            const SizedBox(height: 10),
            TextButton(onPressed: _start, child: const Text('Check again')),
          ],
        );
      case _Stage.error:
        return _gate(
          'Could not save data',
          _error ?? 'Unknown error',
          [
            FilledButton(onPressed: _start, child: const Text('Try again')),
            const SizedBox(height: 10),
            OutlinedButton(
              onPressed: openAccessSettings,
              child: const Text('Open app settings'),
            ),
          ],
        );
      case _Stage.ready:
        return HomeShell(repo: _repo, onChanged: _refresh);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Study Planner',
      scaffoldMessengerKey: _messenger,
      debugShowCheckedModeBanner: false,
      theme: _dark,
      darkTheme: _dark,
      themeMode: ThemeMode.dark, // লাইট থিম পরে আলাদা palette দিয়ে যাচাই হবে
      home: _home(),
    );
  }
}

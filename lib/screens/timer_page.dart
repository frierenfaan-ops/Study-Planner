import 'dart:async';
import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/app_repository.dart';
import '../services/notifications.dart';

/// পড়ার টাইমার।
/// - সময় ঘড়ির ওপর হিসাব হয়। অবস্থা ফাইলে সেভ থাকে।
/// - অ্যাপ বন্ধ থাকলেও সতর্কবার্তা ফোনের শিডিউল থেকে আসে।
/// - অ্যাপ ফিরে খুললে বন্ধ থাকাকালীন সম্পন্ন ফোকাস ব্লকগুলো বিষয়ে লগ হয়।
class TimerPage extends StatefulWidget {
  final AppRepository repo;
  final VoidCallback onChanged;

  const TimerPage({super.key, required this.repo, required this.onChanged});

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> with WidgetsBindingObserver {
  int _focusMin = 25;
  int _breakMin = 5;
  int _sessionMin = 120;
  String? _subjectId;

  bool _running = false;
  DateTime? _startedAt;
  int _accumulated = 0; // পজ হওয়ার আগের মোট সেকেন্ড
  int _loggedBlocks = 0; // কতগুলো ফোকাস ব্লক লগ হয়েছে
  Timer? _ticker;

  AppRepository get repo => widget.repo;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restore();
    // বিল্ড শেষ হওয়ার পরে লগ করা হয়, যাতে প্যারেন্টের setState-এর সাথে সংঘর্ষ না হয়।
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_running && !_finished) {
        _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      }
      _sync();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // অ্যাপ খোলা: সরাসরি notification দেখানো হবে, তাই শিডিউল করা গুলো বাতিল।
      Notif.cancelTimerAlerts();
      _sync();
    } else if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      // অ্যাপ ব্যাকগ্রাউন্ডে: এখন থেকে ফোনের শিডিউল থেকে alert আসবে।
      if (_running) _scheduleAlerts();
    }
  }

  void _restore() {
    final t = repo.settings.timer;
    if (t == null) return;
    _focusMin = (t['focusMin'] ?? 25) as int;
    _breakMin = (t['breakMin'] ?? 5) as int;
    _sessionMin = (t['sessionMin'] ?? 120) as int;
    _subjectId = t['subjectId'] as String?;
    _accumulated = (t['accumulated'] ?? 0) as int;
    _loggedBlocks = (t['loggedBlocks'] ?? 0) as int;
    final started = t['startedAt'] as String?;
    _startedAt = started == null ? null : DateTime.tryParse(started);
    _running = t['running'] == true && _startedAt != null;
    if (_finished) {
      _running = false;
      _startedAt = null;
      _accumulated = _sessionTotal;
    }
  }

  void _persist() {
    repo.settings.timer = {
      'focusMin': _focusMin,
      'breakMin': _breakMin,
      'sessionMin': _sessionMin,
      'subjectId': _subjectId,
      'accumulated': _accumulated,
      'loggedBlocks': _loggedBlocks,
      'startedAt': _startedAt?.toIso8601String(),
      'running': _running,
    };
    repo.saveAll();
  }

  /// নির্বাচিত বিষয়; বিষয় মুছে গেলে প্রথম বিষয়।
  String? get _subject {
    if (repo.subjects.isEmpty) return null;
    final id = _subjectId;
    if (id != null && repo.subjectById(id) != null) return id;
    return repo.subjects.first.id;
  }

  int get _elapsed {
    final live = (_running && _startedAt != null)
        ? DateTime.now().difference(_startedAt!).inSeconds
        : 0;
    return _accumulated + live;
  }

  int get _sessionTotal => _sessionMin * 60;
  int get _cycle => (_focusMin + _breakMin) * 60;
  int get _focusSec => _focusMin * 60;

  int get _elapsedCapped => _elapsed > _sessionTotal ? _sessionTotal : _elapsed;
  bool get _finished => _elapsed >= _sessionTotal;
  bool get _locked => _running || _accumulated > 0;

  int get _focusBlocksDone {
    final e = _elapsedCapped;
    return e ~/ _cycle + ((e % _cycle) >= _focusSec ? 1 : 0);
  }

  bool get _onBreak => !_finished && (_elapsedCapped % _cycle) >= _focusSec;

  int get _phaseLeft {
    final r = _elapsedCapped % _cycle;
    return _onBreak ? _cycle - r : _focusSec - r;
  }

  int get _sessionLeft => _sessionTotal - _elapsedCapped;

  /// সতর্কবার্তাগুলো আগে থেকে শিডিউল করে। প্রতিটি ফোকাস ব্লকের জন্য একটিই, আর সেশন শেষে একটিই।
  void _scheduleAlerts() {
    if (!_running || _subject == null) {
      Notif.cancelTimerAlerts();
      return;
    }
    final now = DateTime.now();
    final e = _elapsed;
    final alerts = <({int id, DateTime at, String title, String body})>[];
    for (var k = 0;; k++) {
      final t = k * _cycle + _focusSec;
      if (t >= _sessionTotal) break;
      if (t > e && k < 80) {
        alerts.add((
          id: 100 + k,
          at: now.add(Duration(seconds: t - e)),
          title: 'Break time',
          body: '$_breakMin minute break. Focus block complete.',
        ));
      }
    }
    alerts.add((
      id: 99,
      at: now.add(Duration(seconds: _sessionTotal - e)),
      title: 'Session complete',
      body: 'Your study session is finished.',
    ));
    Notif.scheduleTimerAlerts(alerts, repo.settings.soundUri);
  }

  void _start() {
    if (_subject == null) return;
    if (_finished) _reset();
    _startedAt = DateTime.now();
    _running = true;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _persist();
    _scheduleAlerts();
    setState(() {});
  }

  void _pause() {
    _accumulated = _elapsed;
    _startedAt = null;
    _running = false;
    _ticker?.cancel();
    _persist();
    Notif.cancelTimerAlerts();
    setState(() {});
    _sync();
  }

  void _reset() {
    _ticker?.cancel();
    _running = false;
    _startedAt = null;
    _accumulated = 0;
    _loggedBlocks = 0;
    _persist();
    Notif.cancelTimerAlerts();
    setState(() {});
  }

  void _tick() {
    if (!mounted) return;
    final finishedNow = _finished;
    if (_finished) {
      _accumulated = _sessionTotal;
      _running = false;
      _startedAt = null;
      _ticker?.cancel();
      _persist();
      Notif.cancelTimerAlerts();
    }
    setState(() {});
    final newBlocks = _sync();
    final sound = repo.settings.soundUri;
    if (finishedNow) {
      Notif.showNow('Session complete', 'Your study session is finished.', sound);
    } else if (newBlocks > 0) {
      Notif.showNow('Break time', '$_breakMin minute break. Focus block complete.', sound);
    }
  }

  /// সম্পন্ন ফোকাস ব্লকগুলো বিষয়ে লগ করে।
  int _sync() {
    final done = _focusBlocksDone;
    if (done <= _loggedBlocks) return 0;
    final sid = _subject;
    final newBlocks = done - _loggedBlocks;
    _loggedBlocks = done;
    if (sid != null) {
      repo.addMinutes(todayKey(), sid, _focusMin * newBlocks);
      Notif.syncAll(repo);
      widget.onChanged();
    }
    _persist();
    return newBlocks;
  }

  String _fmt(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return toBn('${two(m)}:${two(s)}');
  }

  @override
  Widget build(BuildContext context) {
    final subjects = repo.subjects;
    final sid = _subject;
    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const PageHeader(
            title: 'Study timer',
            subtitle: 'Focus block, then break. Completed focus minutes are logged.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Panel(
              child: Column(
                children: [
                  Text(
                    _finished ? 'DONE' : (_onBreak ? 'BREAK' : 'FOCUS'),
                    style: TextStyle(
                      color: _onBreak ? kOk : kAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _fmt(_finished ? 0 : _phaseLeft),
                    style: const TextStyle(
                        color: kText, fontSize: 56, fontWeight: FontWeight.w300),
                  ),
                  const SizedBox(height: 4),
                  Text('Session left ${_fmt(_sessionLeft)}',
                      style: const TextStyle(color: kMuted, fontSize: 13)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: sid == null ? null : (_running ? _pause : _start),
                        icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                        label: Text(_running ? 'Pause' : 'Start'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(onPressed: _reset, child: const Text('Reset')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Panel(
              child: Column(
                children: [
                  _stepper('Focus minutes', _focusMin, 5, 60, 5,
                      (v) => setState(() { _focusMin = v; _persist(); })),
                  _stepper('Break minutes', _breakMin, 1, 30, 1,
                      (v) => setState(() { _breakMin = v; _persist(); })),
                  _stepper('Session minutes', _sessionMin, 30, 480, 30,
                      (v) => setState(() { _sessionMin = v; _persist(); })),
                  const Divider(color: kBorder, height: 20),
                  Row(
                    children: [
                      const Text('Subject', style: TextStyle(color: kMuted)),
                      const Spacer(),
                      if (subjects.isNotEmpty)
                        DropdownButton<String>(
                          dropdownColor: kSurface2,
                          value: sid,
                          underline: const SizedBox.shrink(),
                          style: const TextStyle(color: kText, fontSize: 14),
                          items: [
                            for (final s in subjects)
                              DropdownMenuItem(value: s.id, child: Text(s.name)),
                          ],
                          onChanged: _running
                              ? null
                              : (v) => setState(() { _subjectId = v; _persist(); }),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
            child: Text(
              'Today: ${toBn(repo.minutesInRange([todayKey()]))} minutes studied',
              style: const TextStyle(color: kMuted, fontSize: 12),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepper(String label, int value, int min, int max, int step,
      ValueChanged<int> onChanged) {
    final disabled = _locked;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(color: kText))),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, color: kMuted),
            onPressed: (disabled || value - step < min) ? null : () => onChanged(value - step),
          ),
          SizedBox(
            width: 44,
            child: Text(toBn(value),
                textAlign: TextAlign.center,
                style: const TextStyle(color: kText, fontSize: 15)),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: kMuted),
            onPressed: (disabled || value + step > max) ? null : () => onChanged(value + step),
          ),
        ],
      ),
    );
  }
}

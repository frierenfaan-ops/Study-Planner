import 'dart:async';
import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/app_repository.dart';
import '../services/notifications.dart';

/// পড়ার টাইমার।
/// - পড়ার ব্লক শেষ হলে সেই মিনিট সংশ্লিষ্ট বিষয়ে যোগ হয়।
/// - ব্লক শেষে বিরতির সতর্কবার্তা আসে।
/// - অ্যাপ খোলা থাকলেই টাইমার চলে।
class TimerPage extends StatefulWidget {
  final AppRepository repo;
  final VoidCallback onChanged;

  const TimerPage({super.key, required this.repo, required this.onChanged});

  @override
  State<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends State<TimerPage> {
  int _focusMin = 25;
  int _breakMin = 5;
  int _sessionMin = 120;
  String? _subjectId;

  Timer? _ticker;
  bool _running = false;
  bool _onBreak = false;
  int _phaseLeft = 25 * 60;
  int _sessionLeft = 120 * 60;

  AppRepository get repo => widget.repo;

  String? get _effectiveSubject {
    if (repo.subjects.isEmpty) return null;
    return _subjectId ?? repo.subjects.first.id;
  }

  void _start() {
    if (_effectiveSubject == null) return;
    if (_sessionLeft <= 0) _sessionLeft = _sessionMin * 60;
    if (!_running && !_onBreak && _phaseLeft <= 0) _phaseLeft = _focusMin * 60;
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    setState(() => _running = true);
  }

  void _pause() {
    _ticker?.cancel();
    setState(() => _running = false);
  }

  void _reset() {
    _ticker?.cancel();
    setState(() {
      _running = false;
      _onBreak = false;
      _phaseLeft = _focusMin * 60;
      _sessionLeft = _sessionMin * 60;
    });
  }

  void _tick() {
    if (!mounted) return;
    var focusDone = false;
    setState(() {
      _sessionLeft--;
      _phaseLeft--;
      if (_phaseLeft <= 0) {
        if (!_onBreak) {
          focusDone = true;
          _onBreak = true;
          _phaseLeft = _breakMin * 60;
        } else {
          _onBreak = false;
          _phaseLeft = _focusMin * 60;
        }
      }
    });
    if (focusDone) {
      _logFocusBlock();
      Notif.breakStarted(_breakMin, repo.settings.soundUri);
    }
    if (_sessionLeft <= 0) {
      _ticker?.cancel();
      setState(() {
        _running = false;
        _sessionLeft = 0;
      });
    }
  }

  void _logFocusBlock() {
    final sid = _effectiveSubject;
    if (sid == null) return;
    repo.addMinutes(todayKey(), sid, _focusMin);
    repo.saveAll();
    Notif.syncAll(repo);
    widget.onChanged();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  String _fmt(int seconds) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return toBn('${two(m)}:${two(s)}');
  }

  @override
  Widget build(BuildContext context) {
    final subjects = repo.subjects;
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
                    _onBreak ? 'BREAK' : 'FOCUS',
                    style: TextStyle(
                      color: _onBreak ? kOk : kAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _fmt(_phaseLeft),
                    style: const TextStyle(color: kText, fontSize: 56, fontWeight: FontWeight.w300),
                  ),
                  const SizedBox(height: 4),
                  Text('Session left ${_fmt(_sessionLeft)}',
                      style: const TextStyle(color: kMuted, fontSize: 13)),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      FilledButton.icon(
                        onPressed: _running ? _pause : _start,
                        icon: Icon(_running ? Icons.pause : Icons.play_arrow),
                        label: Text(_running ? 'Pause' : 'Start'),
                      ),
                      const SizedBox(width: 12),
                      OutlinedButton(
                        onPressed: _reset,
                        child: const Text('Reset'),
                      ),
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
                      (v) => setState(() {
                            _focusMin = v;
                            if (!_running && !_onBreak) _phaseLeft = v * 60;
                          })),
                  _stepper('Break minutes', _breakMin, 1, 30, 1,
                      (v) => setState(() => _breakMin = v)),
                  _stepper('Session minutes', _sessionMin, 30, 480, 30,
                      (v) => setState(() {
                            _sessionMin = v;
                            if (!_running) _sessionLeft = v * 60;
                          })),
                  const Divider(color: kBorder, height: 20),
                  Row(
                    children: [
                      const Text('Subject', style: TextStyle(color: kMuted)),
                      const Spacer(),
                      if (subjects.isNotEmpty)
                        DropdownButton<String>(
                          dropdownColor: kSurface2,
                          value: _effectiveSubject,
                          underline: const SizedBox.shrink(),
                          style: const TextStyle(color: kText, fontSize: 14),
                          items: [
                            for (final s in subjects)
                              DropdownMenuItem(value: s.id, child: Text(s.name)),
                          ],
                          onChanged: _running
                              ? null
                              : (v) => setState(() => _subjectId = v),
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
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: const TextStyle(color: kText))),
          IconButton(
            icon: const Icon(Icons.remove_circle_outline, color: kMuted),
            onPressed: (_running || value - step < min) ? null : () => onChanged(value - step),
          ),
          SizedBox(
            width: 44,
            child: Text(toBn(value), textAlign: TextAlign.center,
                style: const TextStyle(color: kText, fontSize: 15)),
          ),
          IconButton(
            icon: const Icon(Icons.add_circle_outline, color: kMuted),
            onPressed: (_running || value + step > max) ? null : () => onChanged(value + step),
          ),
        ],
      ),
    );
  }
}

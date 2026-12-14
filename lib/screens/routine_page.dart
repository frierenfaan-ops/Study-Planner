import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/app_repository.dart';
import '../models/models.dart';
import '../services/notifications.dart';

class RoutinePage extends StatefulWidget {
  final AppRepository repo;
  final VoidCallback onChanged;

  const RoutinePage({super.key, required this.repo, required this.onChanged});

  @override
  State<RoutinePage> createState() => _RoutinePageState();
}

class _RoutinePageState extends State<RoutinePage> {
  /// 0 = এই সপ্তাহ, 1 = আগের সপ্তাহ ...
  int _weekOffset = 0;

  static const double _cell = 32;
  static const double _gap = 1;

  AppRepository get repo => widget.repo;

  List<DateTime> get _days {
    final end = dayOnly(DateTime.now()).subtract(Duration(days: 7 * _weekOffset));
    return List.generate(7, (i) => end.subtract(Duration(days: 6 - i)));
  }

  Future<void> _toggle(String key, String subjectId) async {
    repo.toggleTick(key, subjectId);
    await repo.saveAll();
    await Notif.syncDailyReminder(repo);
    widget.onChanged();
  }

  Future<void> _removeRow(String subjectId) async {
    repo.routine.remove(subjectId);
    await repo.saveAll();
    await Notif.syncDailyReminder(repo);
    widget.onChanged();
  }

  Future<void> _addRow(String subjectId) async {
    repo.routine.add(subjectId);
    await repo.saveAll();
    await Notif.syncDailyReminder(repo);
    widget.onChanged();
  }

  void _pickSubject() {
    final available = repo.subjects.where((s) => !repo.routine.contains(s.id)).toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: kSurface,
      builder: (ctx) {
        if (available.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Text('সব বিষয় ছকে যোগ করা আছে।',
                style: TextStyle(color: kMuted)),
          );
        }
        return ListView(
          shrinkWrap: true,
          children: [
            for (final s in available)
              ListTile(
                leading: CircleAvatar(radius: 6, backgroundColor: Color(s.color)),
                title: Text(s.name, style: const TextStyle(color: kText)),
                onTap: () {
                  Navigator.pop(ctx);
                  _addRow(s.id);
                },
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final days = _days;
    final today = dayOnly(DateTime.now());
    final rows = repo.routineSubjects;
    final rangeLabel =
        '${shortDate(days.first)} – ${shortDate(days.last)}';

    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const PageHeader(
              title: 'Routine',
              subtitle: 'Tap a cell to mark a subject as studied that day',
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Panel(
                child: Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.chevron_left, color: kText),
                      onPressed: () => setState(() => _weekOffset++),
                    ),
                    Expanded(
                      child: Text(rangeLabel,
                          textAlign: TextAlign.center,
                          style: const TextStyle(color: kText, fontSize: 14)),
                    ),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, color: kAccent),
                      tooltip: 'Add subject',
                      onPressed: _pickSubject,
                    ),
                    IconButton(
                      icon: Icon(Icons.chevron_right,
                          color: _weekOffset > 0 ? kText : kBorder),
                      onPressed: _weekOffset > 0
                          ? () => setState(() => _weekOffset--)
                          : null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Panel(
                padding: const EdgeInsets.fromLTRB(8, 10, 8, 10),
                child: Column(
                  children: [
                    Row(
                      children: [
                        const Expanded(
                          child: Text('Subject',
                              style: TextStyle(color: kMuted, fontSize: 12)),
                        ),
                        for (final d in days)
                          SizedBox(
                            width: _cell + _gap * 2,
                            child: Column(
                              children: [
                                Text(weekdayShort(d),
                                    style: const TextStyle(color: kMuted, fontSize: 10)),
                                Text(toBn(two(d.day)),
                                    style: TextStyle(
                                        color: d == today ? kAccent : kText,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (rows.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('ছকে কোনো বিষয় নেই। + চাপো।',
                            style: TextStyle(color: kMuted)),
                      ),
                    for (final s in rows)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 2),
                        child: Row(
                          children: [
                            Expanded(
                              child: GestureDetector(
                                onLongPress: () => _removeRow(s.id),
                                child: Text(
                                  s.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(color: kText, fontSize: 12),
                                ),
                              ),
                            ),
                            for (final d in days) _cellFor(s, d, today),
                          ],
                        ),
                      ),
                    if (rows.isNotEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('Long press a subject name to remove it from the routine.',
                            style: TextStyle(color: kMuted, fontSize: 11)),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _cellFor(Subject s, DateTime d, DateTime today) {
    final key = dateKey(d);
    final future = d.isAfter(today);
    final on = repo.isTicked(key, s.id);
    final color = Color(s.color);
    return GestureDetector(
      onTap: future ? null : () => _toggle(key, s.id),
      child: Container(
        width: _cell,
        height: _cell,
        margin: const EdgeInsets.all(_gap),
        decoration: BoxDecoration(
          color: on ? color.withValues(alpha: 0.25) : kSurface2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: on ? color : kBorder),
        ),
        alignment: Alignment.center,
        child: on
            ? Icon(Icons.check, size: 16, color: color)
            : (future
                ? const SizedBox.shrink()
                : const Icon(Icons.remove, size: 12, color: kMuted)),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/app_repository.dart';
import '../models/models.dart';
import '../services/notifications.dart';

/// রুটিন ছক: সারিতে বিষয়, কলামে দিন। ঘরে ট্যাপ করলে টিক বসে বা সরে।
/// নিচের সারিতে প্রতিদিন কতটি বিষয়ে টিক পড়েছে, তা দেখায়।
class RoutinePage extends StatefulWidget {
  final AppRepository repo;
  final VoidCallback onChanged;

  const RoutinePage({super.key, required this.repo, required this.onChanged});

  @override
  State<RoutinePage> createState() => _RoutinePageState();
}

class _RoutinePageState extends State<RoutinePage> {
  static const double _labelWidth = 96;
  static const double _cellWidth = 40;
  static const double _cellHeight = 44;

  int _weekOffset = 0;
  final ScrollController _scroll = ScrollController();

  AppRepository get repo => widget.repo;

  @override
  void initState() {
    super.initState();
    // শুরুতে সবচেয়ে নতুন দিনগুলো দেখাবে।
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _commit() async {
    final saved = await repo.saveAll();
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not save: ${repo.saveErrors.join(', ')}. Check storage permission.'),
      ));
    }
    if (mounted) setState(() {});
    widget.onChanged();
    Notif.syncAll(repo); // পটভূমিতে, স্ক্রিন আটকায় না
  }

  void _locked() {
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
      content: Text('Locked. Routine can be changed for 24 hours after the day ends.'),
    ));
  }

  Future<void> _toggle(String key, String subjectId) async {
    if (!repo.canEditDay(key)) {
      _locked();
      return;
    }
    repo.toggleTick(key, subjectId);
    await _commit();
  }

  Future<void> _remove(String subjectId) async {
    repo.routine.remove(subjectId);
    await _commit();
  }

  Future<void> _add(String subjectId) async {
    repo.routine.add(subjectId);
    await _commit();
  }

  Future<void> _confirmRemove(Subject s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: Text('Remove ${s.name}?', style: const TextStyle(color: kText)),
        content: const Text(
          'It will be removed from the routine. Past ticks stay saved.',
          style: TextStyle(color: kMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Remove', style: TextStyle(color: kBad)),
          ),
        ],
      ),
    );
    if (ok == true) await _remove(s.id);
  }

  void _pickSubject() {
    final available =
        repo.subjects.where((s) => !repo.routine.contains(s.id)).toList();
    showModalBottomSheet(
      context: context,
      backgroundColor: kSurface,
      builder: (ctx) {
        if (available.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Text('সব বিষয় ছকে যোগ করা আছে।', style: TextStyle(color: kMuted)),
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
                  _add(s.id);
                },
              ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = dayOnly(DateTime.now());
    final end = today.subtract(Duration(days: 7 * _weekOffset));
    final days = List.generate(7, (i) => end.subtract(Duration(days: 6 - i)));
    final rows = repo.routineSubjects;
    final target = repo.settings.minDailySubjects;
    final range = '${shortDate(days.first)} – ${shortDate(days.last)}';

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const PageHeader(
            title: 'Routine',
            subtitle: 'Tap a cell to tick. Long press a subject to remove it.',
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Panel(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left, color: kText),
                    onPressed: () => setState(() => _weekOffset++),
                  ),
                  Expanded(
                    child: Text(range,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: kText, fontSize: 14)),
                  ),
                  IconButton(
                    icon: Icon(Icons.chevron_right,
                        color: _weekOffset > 0 ? kText : kBorder),
                    onPressed:
                        _weekOffset > 0 ? () => setState(() => _weekOffset--) : null,
                  ),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline, color: kAccent),
                    tooltip: 'Add subject',
                    onPressed: _pickSubject,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(4, 10, 4, 10),
              child: rows.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.all(12),
                      child: Text('ছকে কোনো বিষয় নেই। + চাপো।',
                          style: TextStyle(color: kMuted)),
                    )
                  : SingleChildScrollView(
                      controller: _scroll,
                      scrollDirection: Axis.horizontal,
                      child: _table(rows, days, today, target),
                    ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _table(
    List<Subject> rows,
    List<DateTime> days,
    DateTime today,
    int target,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // দিনের শিরোনাম
        Row(
          children: [
            const SizedBox(
              width: _labelWidth,
              child: Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text('Subject', style: TextStyle(color: kMuted, fontSize: 12)),
              ),
            ),
            for (final d in days)
              SizedBox(
                width: _cellWidth,
                child: Column(
                  children: [
                    Text(weekdayShort(d),
                        style: const TextStyle(color: kMuted, fontSize: 10)),
                    Text(toBn(two(d.day)),
                        style: TextStyle(
                          color: d == today ? kAccent : kText,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        )),
                  ],
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        // বিষয়ের সারি
        for (final s in rows)
          Row(
            children: [
              SizedBox(
                width: _labelWidth,
                height: _cellHeight,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onLongPress: () => _confirmRemove(s),
                  child: Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        s.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: kText, fontSize: 12),
                      ),
                    ),
                  ),
                ),
              ),
              for (final d in days) _cellBox(s, d, today),
            ],
          ),
        const SizedBox(height: 6),
        // প্রতিদিনের মোট টিক
        Row(
          children: [
            const SizedBox(
              width: _labelWidth,
              child: Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text('Total', style: TextStyle(color: kMuted, fontSize: 12)),
              ),
            ),
            for (final d in days)
              SizedBox(
                width: _cellWidth,
                child: Center(
                  child: Builder(builder: (_) {
                    final key = dateKey(d);
                    final count = rows.where((s) => repo.isTicked(key, s.id)).length;
                    final ok = target > 0 && count >= target;
                    return Text(
                      toBn(count),
                      style: TextStyle(
                        color: ok ? kOk : kMuted,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    );
                  }),
                ),
              ),
          ],
        ),
      ],
    );
  }

  Widget _cellBox(Subject s, DateTime d, DateTime today) {
    final key = dateKey(d);
    final future = d.isAfter(today);
    final on = repo.isTicked(key, s.id);
    final color = Color(s.color);
    final locked = !repo.canEditDay(key);

    return SizedBox(
      width: _cellWidth,
      height: _cellHeight,
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: future
                ? null
                : locked
                    ? _locked
                    : () => _toggle(key, s.id),
            child: Ink(
              decoration: BoxDecoration(
                color: on ? color.withOpacity(0.25) : kSurface2,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: on ? color : kBorder),
              ),
              child: Center(
                child: on
                    ? Icon(Icons.check, size: 16, color: color)
                    : Icon(Icons.remove,
                        size: 12,
                        color: (future || locked) ? kBorder : kMuted),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

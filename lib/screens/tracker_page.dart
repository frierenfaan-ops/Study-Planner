import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/progress_calc.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/app_repository.dart';
import '../models/models.dart';
import '../services/notifications.dart';
import 'subject_editor_page.dart';

class TrackerPage extends StatefulWidget {
  final AppRepository repo;
  final VoidCallback onChanged;

  const TrackerPage({super.key, required this.repo, required this.onChanged});

  @override
  State<TrackerPage> createState() => _TrackerPageState();
}

class _TrackerPageState extends State<TrackerPage> {
  String? _selectedId;

  static const double _cell = 46;

  AppRepository get repo => widget.repo;

  Subject? get _subject {
    if (repo.subjects.isEmpty) return null;
    return repo.subjectById(_selectedId ?? '') ?? repo.subjects.first;
  }

  bool _sameDay(DateTime? a, DateTime? b) =>
      a == null ? b == null : (b != null && dateKey(a) == dateKey(b));

  /// কোনো আসল পরিবর্তন না হলে (একই মান) লক বা সেভ কিছুই হবে না।
  bool _same(ChapterProgress a, ChapterProgress b) =>
      a.level == b.level &&
      a.revisions == b.revisions &&
      a.mcq == b.mcq &&
      a.exam == b.exam &&
      _sameDay(a.lastStudied, b.lastStudied);

  Future<void> _update(String chapterId, ChapterProgress p) async {
    final old = repo.progressOf(chapterId);
    if (_same(old, p)) return;
    // স্তর, রিভিশন, MCQ বা Exam বদলালে শেষ পড়ার তারিখ আজ হবে।
    // নিজে তারিখ বাছাই বা মুছলে (তারিখ আলাদা হলে) সেটিই থাকবে।
    var next = p;
    if (_sameDay(old.lastStudied, p.lastStudied)) {
      next = ChapterProgress(
        level: p.level,
        lastStudied: dayOnly(DateTime.now()),
        revisions: p.revisions,
        mcq: p.mcq,
        exam: p.exam,
      );
    }
    p = next;
    if (!repo.canEditChapter(chapterId)) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Locked. Chapter can be changed for 24 hours after the last edit.'),
      ));
      return;
    }
    repo.setProgress(chapterId, p);
    final saved = await repo.saveAll();
    if (mounted) setState(() {});
    widget.onChanged();
    Notif.syncAll(repo);
    if (!saved && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Could not save: ${repo.saveErrors.join(', ')}. Check storage permission.'),
      ));
    }
  }

  /// পারা অবস্থা: পারি না -> আংশিক -> একদম পারি -> পারি না
  void _cycleLevel(String cid, ChapterProgress p) {
    final next = switch (p.level) {
      Level.none => Level.partial,
      Level.partial => Level.full,
      Level.full => Level.none,
    };
    _update(cid, ChapterProgress(
      level: next,
      lastStudied: p.lastStudied,
      revisions: p.revisions,
      mcq: p.mcq,
      exam: p.exam,
    ));
  }

  /// শেষ পড়ার তারিখ: ট্যাপে ক্যালেন্ডার খোলে, লম্বা চাপে মুছে যায়।
  Future<void> _pickDate(String cid, ChapterProgress p) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: p.lastStudied ?? dayOnly(now),
      firstDate: DateTime(2024),
      lastDate: dayOnly(now),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.dark(
            primary: kAccent,
            onPrimary: kBg,
            surface: kSurface2,
            onSurface: kText,
          ),
        ),
        child: child!,
      ),
    );
    if (picked == null) return;
    _setDate(cid, p, dayOnly(picked));
  }

  /// শেষ পড়ার তারিখ: ট্যাপে আজ, লম্বা চাপে মুছে যাবে।
  void _setDate(String cid, ChapterProgress p, DateTime? date) {
    _update(cid, ChapterProgress(
      level: p.level,
      lastStudied: date,
      revisions: p.revisions,
      mcq: p.mcq,
      exam: p.exam,
    ));
  }

  /// রিভিশন: ট্যাপে +১ (১০ পার হলে ০), লম্বা চাপে ০।
  void _bumpRevision(String cid, ChapterProgress p, {bool reset = false}) {
    _update(cid, ChapterProgress(
      level: p.level,
      lastStudied: p.lastStudied,
      revisions: reset ? 0 : (p.revisions + 1) % 10,
      mcq: p.mcq,
      exam: p.exam,
    ));
  }

  void _toggleFlag(String cid, ChapterProgress p, {required bool mcq}) {
    _update(cid, ChapterProgress(
      level: p.level,
      lastStudied: p.lastStudied,
      revisions: p.revisions,
      mcq: mcq ? !p.mcq : p.mcq,
      exam: mcq ? p.exam : !p.exam,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final s = _subject;
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const PageHeader(
              title: 'Chapter tracker',
              subtitle: 'Tap a cell to update it. Long press date or revision to clear.',
            ),
            if (s == null)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('কোনো বিষয় নেই। সেটিংস থেকে যোগ করো।',
                    style: TextStyle(color: kMuted)),
              )
            else ...[
              SizedBox(
                height: 38,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  children: [
                    for (final subj in repo.subjects)
                      Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(subj.name),
                          selected: subj.id == s.id,
                          onSelected: (_) => setState(() => _selectedId = subj.id),
                          selectedColor: Color(subj.color).withOpacity(0.3),
                          backgroundColor: kSurface2,
                          side: BorderSide(color: kBorder),
                          labelStyle: const TextStyle(color: kText, fontSize: 12),
                        ),
                      ),
                  ],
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
                          Expanded(
                            child: Text(
                              'Progress ${pct(repo.subjectPercent(s))}',
                              style: TextStyle(
                                  color: Color(s.color), fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => SubjectEditorPage(
                                  repo: repo,
                                  subject: s,
                                  onChanged: widget.onChanged,
                                ),
                              ),
                            ),
                            icon: const Icon(Icons.edit_outlined, size: 16),
                            label: const Text('Chapters'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Expanded(
                            child: Text('Chapter', style: TextStyle(color: kMuted, fontSize: 11)),
                          ),
                          _head('Level'),
                          _head('Last'),
                          _head('Rev'),
                          _head('MCQ'),
                          _head('Exam'),
                        ],
                      ),
                      const Divider(color: kBorder, height: 12),
                      for (final c in s.chapters) _row(c),
                      if (s.chapters.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: Text('এই বিষয়ে কোনো অধ্যায় নেই।',
                              style: TextStyle(color: kMuted)),
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _head(String t) => SizedBox(
        width: _cell,
        child: Text(t,
            textAlign: TextAlign.center,
            style: const TextStyle(color: kMuted, fontSize: 11)),
      );

  Widget _row(Chapter c) {
    final p = repo.progressOf(c.id);
    final mature = p.isMature;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: kText, fontSize: 13)),
                Text(
                  mature ? 'Mature' : pct(p.score * 100),
                  style: TextStyle(color: mature ? kOk : kMuted, fontSize: 11),
                ),
              ],
            ),
          ),
          _levelCell(c.id, p),
          _cellBox(
            onTap: () => _pickDate(c.id, p),
            onLongPress: () => _setDate(c.id, p, null),
            child: Text(
              p.lastStudied == null ? '—' : shortDate(p.lastStudied!),
              style: const TextStyle(color: kText, fontSize: 11),
            ),
            on: p.lastStudied != null,
          ),
          _cellBox(
            onTap: () => _bumpRevision(c.id, p),
            onLongPress: () => _bumpRevision(c.id, p, reset: true),
            child: Text(toBn(p.revisions),
                style: const TextStyle(color: kText, fontSize: 13)),
            on: p.revisions >= ChapterProgress.minRevisionsForFull,
          ),
          _cellBox(
            onTap: () => _toggleFlag(c.id, p, mcq: true),
            child: _check(p.mcq),
            on: p.mcq,
          ),
          _cellBox(
            onTap: () => _toggleFlag(c.id, p, mcq: false),
            child: _check(p.exam),
            on: p.exam,
          ),
        ],
      ),
    );
  }

  Widget _levelCell(String cid, ChapterProgress p) {
    final label = switch (p.level) {
      Level.full => '✓',
      Level.partial => '½',
      Level.none => '–',
    };
    final color = switch (p.level) {
      Level.full => kOk,
      Level.partial => kWarn,
      Level.none => kMuted,
    };
    return _cellBox(
      onTap: () => _cycleLevel(cid, p),
      on: p.level != Level.none,
      child: Text(label, style: TextStyle(color: color, fontSize: 15, fontWeight: FontWeight.w600)),
    );
  }

  Widget _check(bool on) => on
      ? const Icon(Icons.check, size: 16, color: kOk)
      : const Icon(Icons.remove, size: 14, color: kMuted);

  Widget _cellBox({
    required VoidCallback onTap,
    VoidCallback? onLongPress,
    required Widget child,
    required bool on,
  }) {
    return GestureDetector(
      onTap: onTap,
      onLongPress: onLongPress,
      child: Container(
        width: _cell - 2,
        height: 38,
        margin: const EdgeInsets.symmetric(horizontal: 1),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? kOk.withOpacity(0.12) : kSurface2,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: kBorder),
        ),
        child: child,
      ),
    );
  }
}

import '../core/dates.dart';
import '../core/progress_calc.dart';
import '../models/models.dart';
import 'seed.dart';
import 'storage.dart';

/// সব ডেটা এখানে। UI শুধু এখান থেকে পড়ে এবং এখানে বদলায়।
const List<String> _dataFiles = ['subjects.json', 'tracker.json', 'routines.json', 'daily_log.json', 'settings.json'];

class AppRepository {
  List<Subject> subjects = [];
  Map<String, ChapterProgress> progress = {};
  List<String> routine = [];

  /// তারিখ -> যে বিষয়গুলোতে টিক দেওয়া হয়েছে
  Map<String, List<String>> ticks = {};

  /// তারিখ -> বিষয় -> মিনিট
  Map<String, Map<String, int>> minutes = {};

  AppSettings settings = AppSettings();

  /// আগের ইনস্টলের ডেটা ফোল্ডার থেকে পাওয়া গেছে কি না।
  bool restored = false;

  /// যে ফাইলগুলো নষ্ট বলে পাওয়া গেছে। এগুলো overwrite হবে না, যতক্ষণ ব্যবহারকারী ঠিক না করে।
  final Set<String> blocked = {};

  /// ব্যবহারকারীকে দেখানোর সতর্কবার্তা (নষ্ট ফাইল ইত্যাদি)।
  final List<String> warnings = [];

  /// একটি ফাইল থেকে যা পড়া যায় তা নেয়; নষ্ট হলে blocked করে এবং null দেয়।
  T? _parse<T>(ReadResult r, String name, T Function(Map<String, dynamic>) read) {
    if (r.corrupt) {
      blocked.add(name);
      warnings.add(name);
      return null;
    }
    final data = r.data;
    if (data == null) return null; // ফাইল নেই, তাই defaults ব্যবহার হবে
    try {
      return read(data);
    } catch (_) {
      blocked.add(name);
      warnings.add(name);
      return null;
    }
  }

  Future<void> load() async {
    blocked.clear();
    warnings.clear();

    final s = await Storage.readJson('subjects.json');
    final t = await Storage.readJson('tracker.json');
    final r = await Storage.readJson('routines.json');
    final d = await Storage.readJson('daily_log.json');
    final st = await Storage.readJson('settings.json');

    subjects = _parse(s, 'subjects.json', (j) => (j['subjects'] as List)
            .map((e) => Subject.fromJson(e as Map<String, dynamic>))
            .toList()) ??
        seedSubjects();

    progress = _parse(t, 'tracker.json', (j) => (j['progress'] as Map<String, dynamic>).map(
            (k, v) => MapEntry(k, ChapterProgress.fromJson(v as Map<String, dynamic>)))) ??
        {};

    routine = _parse(r, 'routines.json',
            (j) => List<String>.from(j['subjectIds'] as List)) ??
        seedRoutine();

    final logs = _parse(d, 'daily_log.json', (j) => (
          ticks: (j['ticks'] as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, List<String>.from(v as List))),
          minutes: (j['minutes'] as Map<String, dynamic>).map((k, v) => MapEntry(
              k,
              (v as Map<String, dynamic>).map((a, b) => MapEntry(a, (b as num).toInt())))),
        ));
    if (logs != null) {
      ticks = logs.ticks;
      minutes = logs.minutes;
    }

    settings = _parse(st, 'settings.json', AppSettings.fromJson) ?? AppSettings();

    restored = s.data != null && !s.corrupt;
    if (_applyVerifiedNames()) await saveAll();
    await Storage.snapshotToday(_dataFiles);
  }

  /// আগে ইনস্টলের ডেটায় ডিফল্ট "অধ্যায় ১, ২…" থাকলে যাচাই করা NCTB নাম বসায়।
  /// শুধু তখনই বদলায় যখন সব অধ্যায়ের নাম এখনো ডিফল্ট; নিজের করা নাম নষ্ট হয় না।
  bool _applyVerifiedNames() {
    final placeholder = RegExp(r'^অধ্যায় [০-৯]+$');
    var changed = false;
    for (var i = 0; i < kSeedSubjects.length; i++) {
      final verified = verifiedChaptersFor(i);
      final s = subjectById('s$i');
      if (verified == null || s == null) continue;
      if (!s.chapters.every((c) => placeholder.hasMatch(c.name))) continue;
      if (s.chapters.length == verified.length &&
          s.chapters.indexed.every((e) => e.$2.name == verified[e.$1])) {
        continue;
      }
      s.chapters = [
        for (var c = 0; c < verified.length; c++)
          Chapter(id: 's$i-c$c', name: verified[c]),
      ];
      changed = true;
    }
    return changed;
  }

  /// শেষ save-এ কোন ফাইল লেখা যায়নি। খালি মানে সব ঠিক ছিল।
  final List<String> saveErrors = [];

  /// সব ফাইল সেভ। প্রতিটি ফাইল আলাদাভাবে লেখা হয়: একটি ব্যর্থ হলে বাকিগুলো বন্ধ হয় না।
  /// নষ্ট (blocked) ফাইল কখনো overwrite হয় না।
  /// ফেরত: সব ফাইল সফল হলে true।
  Future<bool> saveAll() async {
    saveErrors.clear();
    // অধ্যায় ট্র্যাকার আগে, কারণ এটিই সবচেয়ে বেশি বদলায়।
    final writes = <String, Map<String, dynamic> Function()>{
      'tracker.json': () => {'progress': progress.map((k, v) => MapEntry(k, v.toJson()))},
      'subjects.json': () => {'subjects': subjects.map((s) => s.toJson()).toList()},
      'routines.json': () => {'subjectIds': routine},
      'daily_log.json': () => {'ticks': ticks, 'minutes': minutes},
      'settings.json': () => settings.toJson(),
    };
    for (final e in writes.entries) {
      if (blocked.contains(e.key)) continue;
      try {
        await Storage.writeJson(e.key, e.value());
      } catch (_) {
        saveErrors.add(e.key);
      }
    }
    await Storage.snapshotToday(_dataFiles);
    return saveErrors.isEmpty;
  }

  // ---- বিষয় ও অধ্যায় ----

  Subject? subjectById(String id) {
    for (final s in subjects) {
      if (s.id == id) return s;
    }
    return null;
  }

  /// রুটিনে থাকা বিষয়, যেগুলো এখনো বিদ্যমান।
  List<Subject> get routineSubjects => [
        for (final id in routine)
          if (subjectById(id) != null) subjectById(id)!
      ];

  void removeSubject(String id) {
    final s = subjectById(id);
    if (s == null) return;
    for (final c in s.chapters) {
      progress.remove(c.id);
    }
    subjects.removeWhere((e) => e.id == id);
    routine.remove(id);
  }

  void removeChapter(String subjectId, String chapterId) {
    final s = subjectById(subjectId);
    if (s == null) return;
    s.chapters.removeWhere((c) => c.id == chapterId);
    progress.remove(chapterId);
  }

  // ---- অধ্যায়ের অগ্রগতি ----

  ChapterProgress progressOf(String chapterId) =>
      progress[chapterId] ?? const ChapterProgress();

  void setProgress(String chapterId, ChapterProgress p) {
    final now = DateTime.now();
    progress[chapterId] = ChapterProgress(
      level: p.level,
      lastStudied: p.lastStudied,
      revisions: p.revisions,
      mcq: p.mcq,
      exam: p.exam,
      editedAt: now,
    );
    settings.lastActivity = now;
  }

  /// অধ্যায়ের তথ্য শেষ পরিবর্তনের ২৪ ঘণ্টার মধ্যে আছে কি না।
  bool canEditChapter(String chapterId) {
    final edited = progressOf(chapterId).editedAt;
    if (edited == null) return true;
    return DateTime.now().difference(edited) < const Duration(hours: 24);
  }

  /// রুটিনের একটি দিন এডিট করা যাবে কি না।
  /// দিনটি শেষ হওয়ার পরের ২৪ ঘণ্টা পর্যন্ত এডিট চলবে।
  bool canEditDay(String date) {
    final lock = parseKey(date).add(const Duration(hours: 48));
    return DateTime.now().isBefore(lock);
  }

  // ---- রুটিন ও দৈনিক লগ ----

  bool isTicked(String date, String subjectId) =>
      ticks[date]?.contains(subjectId) ?? false;

  void toggleTick(String date, String subjectId) {
    final list = ticks.putIfAbsent(date, () => []);
    if (list.contains(subjectId)) {
      list.remove(subjectId);
    } else {
      list.add(subjectId);
    }
    // শুধু আজকের কাজ ২৪ ঘণ্টা নিষ্ক্রিয়তার হিসাবে গোনা হয়।
    if (date == todayKey()) settings.lastActivity = DateTime.now();
  }

  void addMinutes(String date, String subjectId, int m) {
    final day = minutes.putIfAbsent(date, () => {});
    day[subjectId] = (day[subjectId] ?? 0) + m;
    settings.lastActivity = DateTime.now();
  }

  /// ওই দিনে কোনো পড়া হয়েছে কি না। নোটিফিকেশনের জন্য ব্যবহৃত।
  bool studiedOn(String date) {
    if (minutes[date]?.values.any((m) => m > 0) ?? false) return true;
    if (ticks[date]?.isNotEmpty ?? false) return true;
    return progress.values.any(
        (p) => p.lastStudied != null && dateKey(p.lastStudied!) == date);
  }

  int minutesInRange(List<String> days, {String? subjectId}) {
    var total = 0;
    for (final d in days) {
      final day = minutes[d] ?? {};
      if (subjectId == null) {
        total += day.values.fold(0, (a, b) => a + b);
      } else {
        total += day[subjectId] ?? 0;
      }
    }
    return total;
  }

  // ---- হিসাব ----

  /// আজ রুটিনের কতগুলো বিষয়ে টিক পড়েছে।
  int get todayTickCount {
    final today = ticks[todayKey()] ?? const <String>[];
    return routine.where((id) => subjectById(id) != null && today.contains(id)).length;
  }

  /// সব বিষয়ের অগ্রগতি মিলিয়ে একটি শতকরা হার।
  double get overallPercent => ProgressCalc.overallPercent({
        for (final s in subjects)
          s.id: [for (final c in s.chapters) progressOf(c.id)],
      });

  double subjectPercent(Subject s) =>
      ProgressCalc.subjectPercent([for (final c in s.chapters) progressOf(c.id)]);

  /// ডিসিপ্লিন: শুরুর তারিখ থেকে আজ পর্যন্ত প্রতিদিনের স্কোরের গড়।
  /// প্রতিদিনের লক্ষ্য = সেটিংসের "Daily minimum subjects"।
  /// যতটি বিষয়ে টিক পড়েছে, লক্ষ্যের তুলনায় সেটি হলো সেই দিনের স্কোর।
  /// লক্ষ্যের বেশি টিক করলে স্কোর ১০০%-এর বেশি হয় না।
  /// কোনো দিন একদম টিক না হলে ওই দিনের স্কোর ০।
  double get disciplinePercent {
    final rows = routine.where((id) => subjectById(id) != null).toList();
    if (rows.isEmpty) return 0;
    // রুটিনে লক্ষ্যের চেয়ে কম বিষয় থাকলে লক্ষ্য রুটিনের সংখ্যায় সীমিত হবে।
    final target = settings.minDailySubjects < rows.length
        ? settings.minDailySubjects
        : rows.length;
    if (target <= 0) return 0;

    var days = daysBetween(settings.startDate, todayKey());
    // আজ এখনো কিছু টিক না দিলে আজকের দিনটি গণনায় আনা হয় না (সকালে ০% দেখাবে না)।
    if ((ticks[todayKey()] ?? const <String>[]).isEmpty) {
      days = days.where((d) => d != todayKey()).toList();
    }
    if (days.isEmpty) return 0;

    var sum = 0.0;
    for (final d in days) {
      final ticked = (ticks[d] ?? const <String>[]).where(rows.contains).length;
      sum += (ticked >= target ? target : ticked) / target;
    }
    return sum / days.length * 100;
  }
}

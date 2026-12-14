import '../core/dates.dart';
import '../core/progress_calc.dart';
import '../models/models.dart';
import 'seed.dart';
import 'storage.dart';

/// সব ডেটা এখানে। UI শুধু এখান থেকে পড়ে এবং এখানে বদলায়।
class AppRepository {
  List<Subject> subjects = [];
  Map<String, ChapterProgress> progress = {};
  List<String> routine = [];

  /// তারিখ -> যে বিষয়গুলোতে টিক দেওয়া হয়েছে
  Map<String, List<String>> ticks = {};

  /// তারিখ -> বিষয় -> মিনিট
  Map<String, Map<String, int>> minutes = {};

  AppSettings settings = AppSettings();

  Future<void> load() async {
    final s = await Storage.readJson('subjects.json');
    if (s == null) {
      subjects = seedSubjects();
      routine = seedRoutine();
      await saveAll();
      return;
    }
    subjects = (s['subjects'] as List)
        .map((e) => Subject.fromJson(e as Map<String, dynamic>))
        .toList();

    final t = await Storage.readJson('tracker.json');
    progress = t == null
        ? {}
        : (t['progress'] as Map<String, dynamic>).map((k, v) =>
            MapEntry(k, ChapterProgress.fromJson(v as Map<String, dynamic>)));

    final r = await Storage.readJson('routines.json');
    routine = r == null ? seedRoutine() : List<String>.from(r['subjectIds'] as List);

    final d = await Storage.readJson('daily_log.json');
    if (d != null) {
      ticks = (d['ticks'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, List<String>.from(v as List)));
      minutes = (d['minutes'] as Map<String, dynamic>).map((k, v) => MapEntry(
          k,
          (v as Map<String, dynamic>)
              .map((a, b) => MapEntry(a, (b as num).toInt()))));
    }

    final st = await Storage.readJson('settings.json');
    if (st != null) settings = AppSettings.fromJson(st);
  }

  Future<void> saveAll() async {
    await Storage.writeJson(
        'subjects.json', {'subjects': subjects.map((s) => s.toJson()).toList()});
    await Storage.writeJson('tracker.json',
        {'progress': progress.map((k, v) => MapEntry(k, v.toJson()))});
    await Storage.writeJson('routines.json', {'subjectIds': routine});
    await Storage.writeJson('daily_log.json', {'ticks': ticks, 'minutes': minutes});
    await Storage.writeJson('settings.json', settings.toJson());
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

  void setProgress(String chapterId, ChapterProgress p) => progress[chapterId] = p;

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
  }

  void addMinutes(String date, String subjectId, int m) {
    final day = minutes.putIfAbsent(date, () => {});
    day[subjectId] = (day[subjectId] ?? 0) + m;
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

  /// সব বিষয়ের অগ্রগতি মিলিয়ে একটি শতকরা হার।
  double get overallPercent => ProgressCalc.overallPercent({
        for (final s in subjects)
          s.id: [for (final c in s.chapters) progressOf(c.id)],
      });

  double subjectPercent(Subject s) =>
      ProgressCalc.subjectPercent([for (final c in s.chapters) progressOf(c.id)]);

  /// শুরুর তারিখ থেকে আজ পর্যন্ত: রুটিনের যত ঘর ছিল, তার মধ্যে যতগুলোতে টিক।
  double get disciplinePercent {
    final days = daysBetween(settings.startDate, todayKey());
    final rows = routine.where((id) => subjectById(id) != null).toList();
    final total = days.length * rows.length;
    var ticked = 0;
    for (final d in days) {
      ticked += (ticks[d] ?? const <String>[]).where(rows.contains).length;
    }
    return ProgressCalc.disciplinePercent(ticked, total);
  }
}

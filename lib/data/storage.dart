import 'dart:convert';
import 'dart:io';

/// প্রধান ডেটা ফোল্ডার। "All files access" দিলে এখানে থাকে, আনইনস্টলেও যায় না।
const String kDataFolder = '/storage/emulated/0/Documents/StudyPlanner';

/// অনুমতি না থাকলে বিকল্প ফোল্ডার (অ্যাপের নিজস্ব বাইরের ফোল্ডার)।
/// এখানকার ডেটা অ্যাপ আনইনস্টল করলে মুছে যেতে পারে, তাই অ্যাপ সতর্ক করে।
const String kFallbackFolder =
    '/storage/emulated/0/Android/data/com.studyplanner.study_planner/files/StudyPlanner';

/// একটি ফাইল পড়ার ফল।
/// - data: পড়া গেলে JSON
/// - corrupt: ফাইল আছে কিন্তু পড়া যায়নি (নষ্ট)
/// - কোনোটিই না: ফাইল নেই (প্রথমবার চালু)
class ReadResult {
  final Map<String, dynamic>? data;
  final bool corrupt;
  const ReadResult(this.data, this.corrupt);
}

/// ফাইল পড়া ও লেখার একমাত্র জায়গা।
class Storage {
  static Directory? _dir;

  /// বিকল্প ফোল্ডার ব্যবহার হচ্ছে কি না (UI-তে সতর্কবার্তার জন্য)।
  static bool usingFallback = false;

  /// লেখার সারি। একসাথে দুটো লেখা একই ফাইল নষ্ট করতে পারে না।
  static Future<void> _chain = Future.value();

  /// ফোল্ডার আবার যাচাই করতে দেয় (অনুমতি দেওয়ার পরে)।
  static void resetCache() {
    _dir = null;
  }

  /// ফোল্ডার লেখার উপযোগী কি না, একটি ছোট পরীক্ষা ফাইল লিখে।
  static Future<Directory?> _tryUse(String path) async {
    try {
      final d = Directory(path);
      if (!await d.exists()) {
        await d.create(recursive: true);
      }
      final probe = File('${d.path}/.probe');
      await probe.writeAsString('ok', flush: true);
      await probe.delete();
      return d;
    } catch (_) {
      return null;
    }
  }

  static Future<Directory> _dataDir() async {
    final cached = _dir;
    if (cached != null) return cached;

    final preferred = await _tryUse(kDataFolder);
    if (preferred != null) {
      usingFallback = false;
      _dir = preferred;
      return preferred;
    }

    final fallback = await _tryUse(kFallbackFolder) ?? Directory(kFallbackFolder);
    usingFallback = true;
    _dir = fallback;
    return fallback;
  }

  /// ফাইল পড়ে। নষ্ট ফাইলকে কখনো মুছে বা overwrite করে না।
  /// নষ্ট ফাইলের একটি কপি ".broken-<সময়>" নামে রাখে।
  /// লেখার মাঝপথে থেমে গেলে ".tmp" ফাইল থেকে উদ্ধার করে।
  static Future<ReadResult> readJson(String name) async {
    final dir = await _dataDir();
    final file = File('${dir.path}/$name');
    final temp = File('${file.path}.tmp');

    File? source;
    if (await file.exists()) {
      source = file;
    } else if (await temp.exists()) {
      source = temp; // লেখা মাঝপথে থেমেছিল, সম্পূর্ণ নতুন কপিটি নাও
    } else {
      return const ReadResult(null, false);
    }

    try {
      final decoded = jsonDecode(await source.readAsString());
      if (decoded is! Map) throw const FormatException('not a JSON object');
      return ReadResult(Map<String, dynamic>.from(decoded), false);
    } catch (_) {
      try {
        final stamp = DateTime.now().millisecondsSinceEpoch;
        await source.copy('${file.path}.broken-$stamp');
      } catch (_) {}
      return const ReadResult(null, true);
    }
  }

  /// লেখা সারিবদ্ধ। প্রথমে ".tmp"-এ লেখা, flush, তারপর নাম বদল।
  static Future<void> writeJson(String name, Map<String, dynamic> data) {
    final next = _chain.then((_) => _write(name, data));
    _chain = next.catchError((_) {});
    return next;
  }

  static Future<void> _write(String name, Map<String, dynamic> data) async {
    final dir = await _dataDir();
    final target = File('${dir.path}/$name');
    final temp = File('${target.path}.tmp');
    await temp.writeAsString(jsonEncode(data), flush: true);
    await temp.rename(target.path);
  }

  /// আজকের backups/YYYY-MM-DD/ ফোল্ডারে ফাইলের সর্বশেষ কপি রাখে। প্রতিবার সেভের পরে নতুন হয়।
  /// কোনো ফাইল না থাকলে ফোল্ডার বানায় না। সর্বোচ্চ ১৪ দিনের ফোল্ডার থাকে।
  static Future<void> snapshotToday(List<String> names) async {
    try {
      final dir = await _dataDir();
      final now = DateTime.now();
      String p2(int n) => n.toString().padLeft(2, '0');
      final key = '${now.year}-${p2(now.month)}-${p2(now.day)}';

      final existing = <File>[];
      for (final n in names) {
        final f = File('${dir.path}/$n');
        if (await f.exists()) existing.add(f);
      }
      if (existing.isEmpty) return;

      final target = Directory('${dir.path}/backups/$key');
      if (!await target.exists()) await target.create(recursive: true);
      for (final f in existing) {
        await f.copy('${target.path}/${f.uri.pathSegments.last}');
      }

      final root = Directory('${dir.path}/backups');
      final dirs = (await root.list().toList()).whereType<Directory>().toList()
        ..sort((a, b) => a.path.compareTo(b.path));
      while (dirs.length > 14) {
        await dirs.removeAt(0).delete(recursive: true);
      }
    } catch (_) {}
  }
}

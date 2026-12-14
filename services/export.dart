import 'dart:io';
import 'package:share_plus/share_plus.dart';
import '../core/dates.dart';
import '../data/app_repository.dart';
import '../data/storage.dart';

const List<String> _dataFiles = [
  'subjects.json',
  'tracker.json',
  'routines.json',
  'daily_log.json',
  'settings.json',
];

/// ডেটা ফাইলগুলো শেয়ার করে (Google Drive ইত্যাদিতে পাঠানো যাবে)।
Future<void> shareBackup() async {
  final files = <XFile>[];
  for (final name in _dataFiles) {
    final f = File('$kDataFolder/$name');
    if (await f.exists()) files.add(XFile(f.path));
  }
  if (files.isEmpty) return;
  await Share.shareXFiles(files, subject: 'Study Planner backup');
}

/// অধ্যায়ের অগ্রগতি CSV হিসেবে। Excel-এ খোলা যায়।
Future<void> exportProgressCsv(AppRepository repo) async {
  final buf = StringBuffer('\uFEFFSubject,Chapter,Level,LastStudied,Revisions,MCQ,Exam,Score\n');
  for (final s in repo.subjects) {
    for (final c in s.chapters) {
      final p = repo.progressOf(c.id);
      buf.writeln([
        _q(s.name),
        _q(c.name),
        p.level.name,
        p.lastStudied == null ? '' : dateKey(p.lastStudied!),
        p.revisions,
        p.mcq,
        p.exam,
        (p.score * 100).round(),
      ].join(','));
    }
  }
  final dir = Directory('$kDataFolder/exports');
  if (!await dir.exists()) await dir.create(recursive: true);
  final file = File('${dir.path}/progress.csv');
  await file.writeAsString(buf.toString());
  await Share.shareXFiles([XFile(file.path)], subject: 'Study progress');
}

String _q(String s) => '"${s.replaceAll('"', '""')}"';

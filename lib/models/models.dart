import '../core/dates.dart';

class Chapter {
  final String id;
  String name;

  Chapter({required this.id, required this.name});

  factory Chapter.fromJson(Map<String, dynamic> j) =>
      Chapter(id: j['id'] as String, name: j['name'] as String);

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
}

class Subject {
  final String id;
  String name;
  int color;
  List<Chapter> chapters;

  Subject({
    required this.id,
    required this.name,
    required this.color,
    List<Chapter>? chapters,
  }) : chapters = chapters ?? [];

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: j['id'] as String,
        name: j['name'] as String,
        color: (j['color'] as num).toInt(),
        chapters: (j['chapters'] as List)
            .map((e) => Chapter.fromJson(e as Map<String, dynamic>))
            .toList(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'color': color,
        'chapters': chapters.map((c) => c.toJson()).toList(),
      };
}

class AppSettings {
  bool darkTheme;
  bool notifications;
  int reminderHour;
  int minDailySubjects;
  String startDate;

  /// শেষ কাজের সময় (টিক, পড়ার লগ, অধ্যায় আপডেট)। ২৪ ঘণ্টার নোটিফিকেশনের জন্য।
  DateTime? lastActivity;

  /// কোন দিনের জরুরি রিমাইন্ডার বসানো হয়েছে (YYYY-MM-DD)। দিনে একবারের বেশি আসে না।
  String? lastReminderDate;

  /// টাইমারের অবস্থা। অ্যাপ বন্ধ হলেও এখান থেকে হিসাব চালু হয়।
  Map<String, dynamic>? timer;

  /// "default" = ফোনের নিজস্ব নোটিফিকেশন টোন, অন্যথায় ফোন থেকে বাছাই করা টোনের URI।
  String soundUri;

  AppSettings({
    this.darkTheme = true,
    this.notifications = true,
    this.reminderHour = 21,
    this.minDailySubjects = 7,
    String? startDate,
    this.lastActivity,
    this.soundUri = 'default',
    this.timer,
    this.lastReminderDate,
  }) : startDate = startDate ?? todayKey();

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        darkTheme: (j['darkTheme'] ?? true) as bool,
        notifications: (j['notifications'] ?? true) as bool,
        reminderHour: ((j['reminderHour'] ?? 21) as num).toInt(),
        minDailySubjects: ((j['minDailySubjects'] ?? 7) as num).toInt(),
        soundUri: (j['soundUri'] ?? 'default') as String,
        timer: j['timer'] as Map<String, dynamic>?,
        lastReminderDate: j['lastReminderDate'] as String?,
        lastActivity: j['lastActivity'] == null
            ? null
            : DateTime.tryParse(j['lastActivity'] as String),
        startDate: j['startDate'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'darkTheme': darkTheme,
        'notifications': notifications,
        'reminderHour': reminderHour,
        'minDailySubjects': minDailySubjects,
        'lastActivity': lastActivity?.toIso8601String(),
        'soundUri': soundUri,
        'timer': timer,
        'lastReminderDate': lastReminderDate,
        'startDate': startDate,
      };
}

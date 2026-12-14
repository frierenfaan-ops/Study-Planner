import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../data/app_repository.dart';

/// নোটিফিকেশন তিন ধরনের:
/// 1) দৈনিক ন্যূনতম: নির্ধারিত সময়ে আজকের টিক সংখ্যা লক্ষ্যের কম হলে।
/// 2) ২৪ ঘণ্টা নিষ্ক্রিয়: শেষ কাজের ২৪ ঘণ্টা পরে কোনো কাজ না হলে।
/// 3) বিরতি: টাইমারের ফোকাস ব্লক শেষ হলে।
/// ১ ও ২ অ্যাপ বন্ধ থাকলেও ফোনের শিডিউল থেকে আসে।
class Notif {
  static const int _dailyId = 1;
  static const int _breakId = 2;
  static const int _idleId = 3;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static const NotificationDetails _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'study_reminder',
      'Study reminders',
      channelDescription: 'Study reminders and break alerts',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  static Future<void> init() async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// সব রিমাইন্ডার নতুন করে ঠিক করে। টিক, সেটিংস বা পড়া বদলালে ডাকতে হবে।
  /// UI থেকে নিরাপদে ডাকার জন্য। নোটিফিকেশনের ভুল কখনো স্ক্রিন আটকাবে না।
  static Future<void> syncAll(AppRepository repo) async {
    try {
      await _sync(repo);
    } catch (_) {}
  }

  static Future<void> _sync(AppRepository repo) async {
    await _plugin.cancel(_dailyId);
    await _plugin.cancel(_idleId);
    final s = repo.settings;
    if (!s.notifications) return;

    final now = tz.TZDateTime.now(tz.local);

    // ১) দৈনিক ন্যূনতম
    if (repo.todayTickCount < s.minDailySubjects) {
      final when = tz.TZDateTime(
          tz.local, now.year, now.month, now.day, s.reminderHour);
      if (when.isAfter(now)) {
        await _schedule(
          _dailyId,
          'Study reminder',
          'Today: ${repo.todayTickCount} of ${s.minDailySubjects} subjects ticked. '
              'Study more to reach your goal.',
          when,
        );
      }
    }

    // ২) ২৪ ঘণ্টা কোনো কাজ না হলে
    final last = s.lastActivity;
    if (last != null) {
      final when = tz.TZDateTime.from(last.add(const Duration(hours: 24)), tz.local);
      if (when.isAfter(now)) {
        await _schedule(
          _idleId,
          'No study in 24 hours',
          'You have not updated your study in the last 24 hours. Open the app and continue.',
          when,
        );
      }
    }
  }

  static Future<void> _schedule(
      int id, String title, String body, tz.TZDateTime when) {
    return _plugin.zonedSchedule(
      id,
      title,
      body,
      when,
      _details,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      uiLocalNotificationDateInterpretation:
          UILocalNotificationDateInterpretation.absoluteTime,
    );
  }

  static Future<void> breakStarted(int minutes) => _plugin.show(
        _breakId,
        'Break time',
        '$minutes minute break. Focus block complete.',
        _details,
      );
}

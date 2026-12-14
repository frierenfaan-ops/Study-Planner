import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../data/app_repository.dart';

/// নোটিফিকেশন।
/// - দৈনিক রিমাইন্ডার: নির্ধারিত সময়ে আজকের টিক সংখ্যা ন্যূনতমের কম হলে নোটিফিকেশন।
///   এটি অ্যাপ বন্ধ থাকলেও আসে। টিক বা সেটিংস বদলালে আবার নির্ধারণ হয়।
/// - বিরতির সতর্কবার্তা: টাইমার চলার সময়।
class Notif {
  static const int _dailyId = 1;
  static const int _breakId = 2;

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

  /// আজকের রিমাইন্ডার ঠিক করে।
  /// ন্যূনতম পূরণ হয়ে গেলে বা নোটিফিকেশন বন্ধ থাকলে বাতিল হয়।
  /// নির্ধারিত সময় পার হয়ে গেলে আজকের জন্য আর পাঠানো হয় না।
  static Future<void> syncDailyReminder(AppRepository repo) async {
    await _plugin.cancel(_dailyId);
    final s = repo.settings;
    if (!s.notifications) return;
    if (repo.todayTickCount >= s.minDailySubjects) return;

    final now = tz.TZDateTime.now(tz.local);
    final when = tz.TZDateTime(
        tz.local, now.year, now.month, now.day, s.reminderHour);
    if (!when.isAfter(now)) return;

    await _plugin.zonedSchedule(
      _dailyId,
      'Study reminder',
      'Today: ${repo.todayTickCount} of ${s.minDailySubjects} subjects ticked. '
          'Study more to reach your goal.',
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

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import '../core/dates.dart';
import '../data/app_repository.dart';

/// নোটিফিকেশন। অ্যাপ খোলার সময় একবার যাচাই হয়।
/// অ্যাপ বন্ধ থাকলে নতুন করে কিছু চেক বা পাঠানো হয় না।
class Notif {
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
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
  }

  /// নির্ধারিত সময়ের পরে, আজ কোনো পড়া না হলে রিমাইন্ডার।
  static Future<void> showReminderIfNeeded(AppRepository repo) async {
    if (!repo.settings.notifications) return;
    if (DateTime.now().hour < repo.settings.reminderHour) return;
    if (repo.studiedOn(todayKey())) return;
    await _plugin.show(
      1,
      'Study reminder',
      'আজ এখনো কোনো অধ্যায় পড়া বা এক্সাম দেওয়া হয়নি।',
      _details,
    );
  }

  static Future<void> breakStarted(int minutes) => _plugin.show(
        2,
        'Break time',
        '$minutes minute break. Focus block complete.',
        _details,
      );
}

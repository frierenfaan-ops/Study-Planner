import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../data/app_repository.dart';

/// নোটিফিকেশন তিন ধরনের:
/// 1) দৈনিক ন্যূনতম: নির্ধারিত সময়ে আজকের টিক লক্ষ্যের কম হলে।
/// 2) ২৪ ঘণ্টা নিষ্ক্রিয়: শেষ কাজের ২৪ ঘণ্টা পরে কোনো কাজ না হলে।
/// 3) বিরতি: টাইমারের ফোকাস ব্লক শেষ হলে।
/// ১ ও ২ অ্যাপ বন্ধ থাকলেও ফোনের অ্যালার্ম শিডিউল থেকে আসে।
class Notif {
  static const int _dailyId = 1;
  static const int _breakId = 2;
  static const int _idleId = 3;

  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  static Future<void> init() async {
    tz.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
    await _plugin.initialize(const InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    ));
    await _android?.requestNotificationsPermission();
  }

  /// Android 12+ এ সঠিক সময়ে রিমাইন্ডারের অনুমতি আছে কি না।
  static Future<bool> canScheduleExact() async {
    return (await _android?.canScheduleExactNotifications()) ?? false;
  }

  /// সেটিংস থেকে ডাকলে সিস্টেমের "Alarms & reminders" পেজ খুলবে।
  static Future<void> requestExact() async {
    await _android?.requestExactAlarmsPermission();
  }

  /// প্রতিটি টোনের জন্য আলাদা চ্যানেল (Android চ্যানেলের শব্দ বদলাতে দেয় না)।
  static String _channelIdFor(String sound) {
    var h = 0;
    for (final c in sound.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    return 'study_alerts_$h';
  }

  static Future<AndroidNotificationDetails> _details(String sound) async {
    final id = _channelIdFor(sound);
    final custom = sound == 'default' ? null : UriAndroidNotificationSound(sound);
    await _android?.createNotificationChannel(AndroidNotificationChannel(
      id,
      'Study alerts',
      description: 'Study reminders and break alerts',
      importance: Importance.max,
      playSound: true,
      enableVibration: true,
      sound: custom,
    ));
    return AndroidNotificationDetails(
      id,
      'Study alerts',
      channelDescription: 'Study reminders and break alerts',
      importance: Importance.max,
      priority: Priority.max,
      visibility: NotificationVisibility.public,
      category: AndroidNotificationCategory.reminder,
      playSound: true,
      enableVibration: true,
      sound: custom,
      ticker: 'Study Planner',
    );
  }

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

    final exact = await canScheduleExact();
    final mode = exact
        ? AndroidScheduleMode.exactAllowWhileIdle
        : AndroidScheduleMode.inexactAllowWhileIdle;
    final details = NotificationDetails(android: await _details(s.soundUri));
    final now = tz.TZDateTime.now(tz.local);

    // ১) দৈনিক ন্যূনতম
    if (repo.todayTickCount < s.minDailySubjects) {
      final when = tz.TZDateTime(
          tz.local, now.year, now.month, now.day, s.reminderHour);
      var fire = when;
      // নির্ধারিত সময় পার হয়ে গেলে (অ্যাপ পরে খোলা হলে) ৩০ সেকেন্ড পরে একবার জানানো হবে।
      if (!fire.isAfter(now)) fire = now.add(const Duration(seconds: 30));
      {
        await _schedule(
          _dailyId,
          'Study reminder',
          'Today: ${repo.todayTickCount} of ${s.minDailySubjects} subjects ticked. '
              'Study more to reach your goal.',
          fire,
          details,
          mode,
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
          details,
          mode,
        );
      }
    }
  }

  /// শিডিউল করে। প্লাগিনের পুরনো সংরক্ষিত শিডিউল পড়া না গেলে (আগের ইনস্টলের ডেটা)
  /// সেগুলো মুছে আরেকবার চেষ্টা করে।
  static Future<void> _schedule(int id, String title, String body,
      tz.TZDateTime when, NotificationDetails details, AndroidScheduleMode mode) async {
    Future<void> attempt() => _plugin.zonedSchedule(
          id,
          title,
          body,
          when,
          details,
          androidScheduleMode: mode,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
    try {
      await attempt();
    } catch (_) {
      try {
        await _plugin.cancelAll();
      } catch (_) {}
      await attempt();
    }
  }

  static Future<void> breakStarted(int minutes, String sound) async {
    final details = NotificationDetails(android: await _details(sound));
    await _plugin.show(
      _breakId,
      'Break time',
      '$minutes minute break. Focus block complete.',
      details,
    );
  }

  static const int _timerBase = 100;
  static const int _timerMaxAlerts = 80;

  /// টাইমারের সব সতর্কবার্তা আগে থেকে শিডিউল করে। অ্যাপ বন্ধ থাকলেও আসবে।
  static Future<void> scheduleTimerAlerts(
      List<({DateTime at, String title, String body})> alerts, String sound) async {
    await cancelTimerAlerts();
    final details = NotificationDetails(android: await _details(sound));
    final now = DateTime.now();
    var i = 0;
    for (final a in alerts) {
      if (!a.at.isAfter(now) || i >= _timerMaxAlerts) continue;
      await _schedule(
        _timerBase + i,
        a.title,
        a.body,
        tz.TZDateTime.from(a.at, tz.local),
        details,
        await canScheduleExact()
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
      );
      i++;
    }
  }

  static Future<void> cancelTimerAlerts() async {
    for (var id = _timerBase; id < _timerBase + _timerMaxAlerts; id++) {
      await _plugin.cancel(id);
    }
  }

  /// Settings থেকে: এখনই একটি notification (ফোন notification দেখাতে পারে কি না)।
  static Future<void> testNow() async {
    final details = NotificationDetails(android: await _details('default'));
    await _plugin.show(50, 'Test notification', 'Notifications are working.', details);
  }

  /// Settings থেকে: ১ মিনিট পরের scheduled notification। ফেরত: কোন মোডে শিডিউল হলো।
  static Future<String> testInOneMinute() async {
    final exact = await canScheduleExact();
    final details = NotificationDetails(android: await _details('default'));
    await _schedule(
      51,
      'Scheduled test',
      'This was scheduled one minute ago.',
      tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
      details,
      exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
    return exact ? 'exact alarm' : 'inexact (exact permission not granted)';
  }

  /// অ্যাপ খোলা থাকলে সাথে সাথে notification দেখায়।
  static Future<void> showNow(String title, String body, String sound) async {
    final details = NotificationDetails(android: await _details(sound));
    await _plugin.show(_breakId, title, body, details);
  }
}

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;
import '../core/dates.dart';
import '../data/app_repository.dart';
import 'alarm.dart';

/// নোটিফিকেশন।
/// - শিডিউল (অ্যাপ বন্ধ থাকলেও): নেটিভ AlarmManager (alarm.dart)।
/// - তাৎক্ষণিক (অ্যাপ খোলা থাকলে): flutter_local_notifications।
class Notif {
  static const int _dailyId = 1;
  static const int _breakId = 2;
  static const int _idleId = 3;
  static const int _timerBase = 100; // ফোকাস ব্লক k এর alert = 100 + k (একই ব্লকে একটিই)
  static const int _sessionEndId = 99; // সেশন শেষের alert: একটিই
  static const int _timerMaxAlerts = 80;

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

  /// Android 12+ এ সঠিক সময়ের alarm-এর অনুমতি আছে কি না।
  static Future<bool> canScheduleExact() async {
    return (await _android?.canScheduleExactNotifications()) ?? false;
  }

  /// Settings থেকে: exact alarm অনুমতির পাতা খুলবে।
  static Future<void> requestExact() async {
    await _android?.requestExactAlarmsPermission();
  }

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

  /// UI থেকে নিরাপদে ডাকার জন্য। ভুল হলে স্ক্রিন আটকাবে না।
  static Future<void> syncAll(AppRepository repo) async {
    try {
      await _sync(repo);
    } catch (_) {}
  }

  static Future<void> _sync(AppRepository repo) async {
    await NativeAlarm.cancel(_dailyId);
    await NativeAlarm.cancel(_idleId);
    final s = repo.settings;
    if (!s.notifications) return;

    final now = tz.TZDateTime.now(tz.local);

    // দৈনিক ন্যূনতম: লক্ষ্য পূরণ না হলে।
    // নির্ধারিত সময় সামনে থাকলে সেই সময়ে; পার হয়ে গিয়ে থাকলে দিনে একবার ৩০ সেকেন্ড পরে।
    if (repo.todayTickCount < s.minDailySubjects) {
      final today = todayKey();
      var fire = tz.TZDateTime(tz.local, now.year, now.month, now.day, s.reminderHour);
      var schedule = true;
      if (!fire.isAfter(now)) {
        if (s.lastReminderDate == today) {
          schedule = false; // আজকের জন্য আগেই একবার পাঠানো হয়েছে
        } else {
          fire = now.add(const Duration(seconds: 30));
          s.lastReminderDate = today;
          await repo.saveAll();
        }
      }
      if (schedule) {
        await NativeAlarm.schedule(
          id: _dailyId,
          title: 'Study reminder',
          body: 'Today: ${repo.todayTickCount} of ${s.minDailySubjects} subjects ticked. '
              'Study more to reach your goal.',
          at: fire,
          sound: s.soundUri,
        );
      }
    }

    // ২৪ ঘণ্টা কোনো কাজ না হলে
    final last = s.lastActivity;
    if (last != null) {
      final when = tz.TZDateTime.from(last.add(const Duration(hours: 24)), tz.local);
      if (when.isAfter(now)) {
        await NativeAlarm.schedule(
          id: _idleId,
          title: 'No study in 24 hours',
          body: 'You have not updated your study in the last 24 hours. Open the app and continue.',
          at: when,
          sound: s.soundUri,
        );
      }
    }
  }

  /// টাইমারের সতর্কবার্তা শিডিউল করে। প্রতিটি alert নির্দিষ্ট ID-তে, তাই একই ব্লক দুবার বসে না।
  static Future<void> scheduleTimerAlerts(
      List<({int id, DateTime at, String title, String body})> alerts, String sound) async {
    try {
      await cancelTimerAlerts();
      final now = DateTime.now();
      for (final a in alerts) {
        if (!a.at.isAfter(now)) continue;
        await NativeAlarm.schedule(
          id: a.id,
          title: a.title,
          body: a.body,
          at: a.at,
          sound: sound,
        );
      }
    } catch (_) {}
  }

  static Future<void> cancelTimerAlerts() async {
    for (var id = _sessionEndId; id < _timerBase + _timerMaxAlerts; id++) {
      await NativeAlarm.cancel(id);
    }
  }

  /// অ্যাপ খোলা থাকলে সাথে সাথে notification।
  static Future<void> showNow(String title, String body, String sound) async {
    final details = NotificationDetails(android: await _details(sound));
    await _plugin.show(_breakId, title, body, details);
  }

  static Future<void> breakStarted(int minutes, String sound) =>
      showNow('Break time', '$minutes minute break. Focus block complete.', sound);

  /// Settings থেকে: এখনই একটি notification।
  static Future<void> testNow() async {
    final details = NotificationDetails(android: await _details('default'));
    await _plugin.show(50, 'Test notification', 'Notifications are working.', details);
  }

  /// Settings থেকে: ১ মিনিট পরের শিডিউল। ফেরত: কোন মোডে বসল।
  static Future<String> testInOneMinute({String sound = 'default'}) async {
    final exact = await canScheduleExact();
    await NativeAlarm.cancel(50);
    await NativeAlarm.cancel(51);
    await cancelTimerAlerts();
    await NativeAlarm.schedule(
      id: 51,
      title: 'Scheduled test',
      body: 'This was scheduled one minute ago.',
      at: tz.TZDateTime.now(tz.local).add(const Duration(minutes: 1)),
      sound: sound,
    );
    return exact ? 'exact alarm' : 'alarm (exact permission off)';
  }
}

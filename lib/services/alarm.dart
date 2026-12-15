import 'package:flutter/services.dart';

/// Android-এর নিজস্ব AlarmManager। প্লাগিনের শিডিউল ব্যবস্থার বদলে ব্যবহার হয়।
/// Android 6 থেকে নতুন সব সংস্করণে কাজ করে। ব্যর্থ হলে error ছুড়ে দেয়।
class NativeAlarm {
  static const MethodChannel _channel = MethodChannel('study/alarms');

  static Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required DateTime at,
    required String sound,
  }) async {
    await _channel.invokeMethod('schedule', {
      'id': id,
      'title': title,
      'body': body,
      'at': at.millisecondsSinceEpoch,
      'sound': sound,
    });
  }

  static Future<void> cancel(int id) async {
    try {
      await _channel.invokeMethod('cancel', {'id': id});
    } catch (_) {}
  }
}

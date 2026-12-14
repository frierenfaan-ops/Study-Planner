import 'package:flutter/services.dart';

/// ফোনের নিজস্ব Ringtone picker খোলে।
/// ফেরত: "default" (ফোনের ডিফল্ট টোন), URI (বাছাই করা টোন), বা null (বাতিল)।
class SoundPicker {
  static const MethodChannel _channel = MethodChannel('study/ringtone');

  static Future<String?> pick() async {
    try {
      return await _channel.invokeMethod<String>('pickNotificationSound');
    } catch (_) {
      return null;
    }
  }
}

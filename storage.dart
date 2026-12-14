import 'dart:convert';
import 'dart:io';

/// ডেটা ফোল্ডার। অ্যাপ আনইনস্টল করলেও এই ফোল্ডার থেকে যাবে।
const String kDataFolder = '/storage/emulated/0/Documents/StudyPlanner';

/// ফাইল পড়া ও লেখার একমাত্র জায়গা।
class Storage {
  static Future<Directory> _dataDir() async {
    final dir = Directory(kDataFolder);
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  /// [name] একটি ফাইলের নাম, যেমন 'tracker.json'।
  /// ফাইল না থাকলে null ফেরত দেয়।
  static Future<Map<String, dynamic>?> readJson(String name) async {
    final file = File('${(await _dataDir()).path}/$name');
    if (!await file.exists()) return null;
    try {
      final text = await file.readAsString();
      return jsonDecode(text) as Map<String, dynamic>;
    } catch (_) {
      // ফাইল নষ্ট হলে অ্যাপ ক্র্যাশ করবে না। নষ্ট ফাইলের একটি কপি রাখা হয়।
      await file.copy('${file.path}.broken');
      return null;
    }
  }

  /// JSON লেখে। আগে অস্থায়ী ফাইলে লেখে, তারপর নামায়। এতে লেখার সময় বিদ্যুৎ গেলেও ডেটা নষ্ট হয় না।
  static Future<void> writeJson(String name, Map<String, dynamic> data) async {
    final dir = await _dataDir();
    final target = File('${dir.path}/$name');
    final temp = File('${target.path}.tmp');
    await temp.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    await temp.rename(target.path);
  }
}

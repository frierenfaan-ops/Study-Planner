import 'package:permission_handler/permission_handler.dart';

/// স্টোরেজ অ্যাক্সেস আছে কি না।
/// Android 6-10: READ/WRITE storage অনুমতি।
/// Android 11-16: "All files access" (MANAGE_EXTERNAL_STORAGE)।
Future<bool> hasStorageAccess() async {
  if (await Permission.manageExternalStorage.isGranted) return true;
  return Permission.storage.isGranted;
}

/// অনুমতি চাওয়া। Android 11+ এ সেটিংস পেজ খুলবে, ফেরত আসার পর আবার যাচাই হয়।
Future<bool> requestStorageAccess() async {
  if (await hasStorageAccess()) return true;
  final legacy = await Permission.storage.request();
  if (legacy.isGranted) return true;
  await Permission.manageExternalStorage.request();
  return hasStorageAccess();
}

/// অনুমতি পুরোপুরি বন্ধ থাকলে অ্যাপের সেটিংস খুলবে।
Future<void> openAccessSettings() => openAppSettings();

import 'package:permission_handler/permission_handler.dart';

/// Android 6-10: সাধারণ storage অনুমতি।
/// Android 11 বা তার পরে: "All files access" অনুমতি (সেটিংস পেজ খুলবে)।
Future<void> requestStoragePermission() async {
  if (await Permission.manageExternalStorage.isGranted) return;
  if (await Permission.storage.request().isGranted) return;
  await Permission.manageExternalStorage.request();
}

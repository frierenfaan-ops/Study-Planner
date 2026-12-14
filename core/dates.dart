/// তারিখ ও সংখ্যার সহায়ক ফাংশন।
/// ডেটায় তারিখ সব সময় "YYYY-MM-DD" ফরম্যাটে থাকে। স্ক্রিনে বাংলা সংখ্যা দেখানো হয়।

const Map<String, String> _bnDigits = {
  '0': '০', '1': '১', '2': '২', '3': '৩', '4': '৪',
  '5': '৫', '6': '৬', '7': '৭', '8': '৮', '9': '৯',
};

/// যেকোনো সংখ্যা বা লেখার ইংরেজি সংখ্যাকে বাংলা সংখ্যায় বদলায়।
String toBn(Object value) =>
    value.toString().split('').map((c) => _bnDigits[c] ?? c).join();

String two(int n) => n.toString().padLeft(2, '0');

String dateKey(DateTime d) => '${d.year}-${two(d.month)}-${two(d.day)}';

DateTime dayOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String todayKey() => dateKey(DateTime.now());

DateTime parseKey(String key) {
  final p = key.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

/// দুই তারিখের মধ্যে সব দিনের তালিকা (দুটোই অন্তর্ভুক্ত)।
List<String> daysBetween(String from, String to) {
  final out = <String>[];
  var d = parseKey(from);
  final end = parseKey(to);
  while (!d.isAfter(end)) {
    out.add(dateKey(d));
    d = DateTime(d.year, d.month, d.day + 1);
  }
  return out;
}

/// ১৪/১২ ফরম্যাটে বাংলা সংখ্যা।
String shortDate(DateTime d) => '${toBn(two(d.day))}/${toBn(two(d.month))}';

const List<String> _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

String weekdayShort(DateTime d) => _weekdays[d.weekday - 1];

String longDate(DateTime d) =>
    '${weekdayShort(d)}, ${d.day} ${_months[d.month - 1]} ${d.year}';

/// একটি অনন্য আইডি। কোনো নতুন বিষয় বা অধ্যায়ের জন্য।
String newId() => DateTime.now().microsecondsSinceEpoch.toString();

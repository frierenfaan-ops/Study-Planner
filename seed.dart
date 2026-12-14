import '../core/dates.dart';
import '../core/theme.dart';
import '../models/models.dart';

/// প্রথমবার চালু হওয়ার সময় যে বিষয়গুলো যোগ হবে।
/// এই বিষয়গুলো পরে সেটিংস থেকে বদলানো, মুছে ফেলা বা নতুন যোগ করা যাবে।
const List<String> _seedSubjects = [
  'বাংলা ১ম পত্র',
  'বাংলা ২য় পত্র',
  'ইংরেজি ১ম পত্র',
  'ইংরেজি ২য় পত্র',
  'গণিত',
  'উচ্চতর গণিত',
  'ধর্ম',
  'বাংলাদেশ ও বিশ্বপরিচয়',
  'ICT',
  'পদার্থবিজ্ঞান',
  'রসায়ন',
  'জীববিজ্ঞান',
];

/// বিষয়ের অধ্যায়ের নাম এখনো যাচাই বাকি। আপাতত অধ্যায় ১ থেকে ১০ দেওয়া আছে।
/// সঠিক NCTB অধ্যায়ের নাম পাওয়ার পর এখানে বা অ্যাপের বিষয় এডিটরে বদলানো যাবে।
const int _placeholderChapters = 10;

List<Subject> seedSubjects() {
  final subjects = <Subject>[];
  for (var i = 0; i < _seedSubjects.length; i++) {
    final sid = 's$i';
    subjects.add(Subject(
      id: sid,
      name: _seedSubjects[i],
      color: kSubjectColors[i % kSubjectColors.length],
      chapters: List.generate(
        _placeholderChapters,
        (c) => Chapter(id: '$sid-c$c', name: 'অধ্যায় ${toBn(c + 1)}'),
      ),
    ));
  }
  return subjects;
}

/// শুরুতে রুটিনে সব বিষয় থাকবে। ছক থেকে সরানো বা যোগ করা যাবে।
List<String> seedRoutine() => [for (var i = 0; i < _seedSubjects.length; i++) 's$i'];

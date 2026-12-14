/// পারা অবস্থা: একদম পারি / আংশিক / পারি না
enum Level { full, partial, none }

/// একটি অধ্যায়ের অবস্থা।
/// পাঁচটি ঘর, প্রতিটির মূল্য সমান (২০%)।
class ChapterProgress {
  final Level level;
  final DateTime? lastStudied;
  final int revisions;
  final bool mcq;
  final bool exam;

  /// শেষ পরিবর্তনের সময়। ২৪ ঘণ্টা পরে এই অধ্যায় লক হয়ে যায়।
  final DateTime? editedAt;

  const ChapterProgress({
    this.level = Level.none,
    this.lastStudied,
    this.revisions = 0,
    this.mcq = false,
    this.exam = false,
    this.editedAt,
  });

  /// রিভিশন কত বার হলে ঘর পূর্ণ ধরা হবে। পরে সেটিংস থেকে বদলানো যাবে।
  static const int minRevisionsForFull = 1;

  /// ০.০ থেকে ১.০ এর মধ্যে স্কোর।
  double get score {
    final levelScore = switch (level) {
      Level.full => 1.0,
      Level.partial => 0.5,
      Level.none => 0.0,
    };
    final points = levelScore +
        (lastStudied != null ? 1 : 0) +
        (revisions >= minRevisionsForFull ? 1 : 0) +
        (mcq ? 1 : 0) +
        (exam ? 1 : 0);
    return points / 5;
  }

  /// সব ঘরে ইতিবাচক উত্তর থাকলে অধ্যায়টি "পরিপক্ক"।
  bool get isMature => score >= 1.0;

  ChapterProgress copyWith({
    Level? level,
    DateTime? lastStudied,
    int? revisions,
    bool? mcq,
    bool? exam,
  }) {
    return ChapterProgress(
      level: level ?? this.level,
      lastStudied: lastStudied ?? this.lastStudied,
      revisions: revisions ?? this.revisions,
      mcq: mcq ?? this.mcq,
      exam: exam ?? this.exam,
    );
  }

  Map<String, dynamic> toJson() => {
        'level': level.name,
        'lastStudied': lastStudied?.toIso8601String(),
        'revisions': revisions,
        'mcq': mcq,
        'exam': exam,
        'editedAt': editedAt?.toIso8601String(),
      };

  factory ChapterProgress.fromJson(Map<String, dynamic> j) => ChapterProgress(
        level: Level.values.firstWhere(
          (e) => e.name == j['level'],
          orElse: () => Level.none,
        ),
        lastStudied: j['lastStudied'] == null
            ? null
            : DateTime.tryParse(j['lastStudied'] as String),
        revisions: (j['revisions'] ?? 0) as int,
        mcq: (j['mcq'] ?? false) as bool,
        exam: (j['exam'] ?? false) as bool,
        editedAt: j['editedAt'] == null
            ? null
            : DateTime.tryParse(j['editedAt'] as String),
      );
}

/// সব হিসাব এক জায়গায়। UI এখান থেকেই সংখ্যা নেবে।
class ProgressCalc {
  /// বিষয়ের অগ্রগতি = ওই বিষয়ের সব অধ্যায়ের গড়, শতাংশে।
  static double subjectPercent(List<ChapterProgress> chapters) {
    if (chapters.isEmpty) return 0;
    final total = chapters.fold<double>(0, (sum, c) => sum + c.score);
    return total / chapters.length * 100;
  }

  /// সামগ্রিক অগ্রগতি = সব বিষয়ের গড়, শতাংশে।
  static double overallPercent(Map<String, List<ChapterProgress>> subjects) {
    if (subjects.isEmpty) return 0;
    final total = subjects.values
        .map(subjectPercent)
        .fold<double>(0, (sum, p) => sum + p);
    return total / subjects.length;
  }

  /// ডিসিপ্লিন স্কোর = যতগুলো ঘরে টিক দেওয়া হয়েছে, তার শতকরা হার।
  /// [ticked] ও [total] সব দিনের যোগফল। কোনো দিন বাদ গেলে total বাড়ে, স্কোর কমে।
  static double disciplinePercent(int ticked, int total) {
    if (total == 0) return 0;
    return ticked / total * 100;
  }
}

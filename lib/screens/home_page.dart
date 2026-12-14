import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/app_repository.dart';

class HomePage extends StatelessWidget {
  final AppRepository repo;

  const HomePage({super.key, required this.repo});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final weekDays = daysBetween(
      dateKey(now.subtract(const Duration(days: 6))),
      todayKey(),
    );
    final weekMinutes = repo.minutesInRange(weekDays);

    return SafeArea(
      child: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          PageHeader(title: 'Overview', subtitle: longDate(now)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(child: _stat('Overall (chapters)', pct(repo.overallPercent), kAccent)),
                const SizedBox(width: 10),
                Expanded(child: _stat('Discipline (daily ticks)', pct(repo.disciplinePercent), kOk)),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Panel(
              child: Row(
                children: [
                  const Text('Study, last 7 days', style: TextStyle(color: kMuted)),
                  const Spacer(),
                  Text(
                    '${toBn(weekMinutes ~/ 60)}h ${toBn(weekMinutes % 60)}m',
                    style: const TextStyle(
                        color: kText, fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Panel(
              child: Row(
                children: [
                  const Text('Today, subjects ticked', style: TextStyle(color: kMuted)),
                  const Spacer(),
                  Text(
                    '${toBn(repo.todayTickCount)} / ${toBn(repo.settings.minDailySubjects)}',
                    style: TextStyle(
                      color: repo.todayTickCount >= repo.settings.minDailySubjects ? kOk : kWarn,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 18, 16, 8),
            child: Text('Subjects', style: TextStyle(color: kMuted, fontSize: 13)),
          ),
          for (final s in repo.subjects)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
              child: Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(s.name,
                              style: const TextStyle(color: kText, fontSize: 14),
                              overflow: TextOverflow.ellipsis),
                        ),
                        Text(pct(repo.subjectPercent(s)),
                            style: const TextStyle(color: kText, fontSize: 14)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: repo.subjectPercent(s) / 100,
                        minHeight: 6,
                        backgroundColor: kSurface2,
                        color: Color(s.color),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, Color color) {
    return Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 6),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 26, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}

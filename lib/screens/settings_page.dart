import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/app_repository.dart';
import '../data/storage.dart';
import '../models/models.dart';
import '../services/export.dart';
import '../services/notifications.dart';
import '../services/sound.dart';
import 'subject_editor_page.dart';

class SettingsPage extends StatefulWidget {
  final AppRepository repo;
  final VoidCallback onChanged;

  const SettingsPage({super.key, required this.repo, required this.onChanged});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  AppRepository get repo => widget.repo;
  AppSettings get st => repo.settings;

  Future<void> _saveAndRefresh() async {
    await repo.saveAll();
    if (mounted) setState(() {});
    widget.onChanged();
    Notif.syncAll(repo); // পটভূমিতে
  }

  Future<void> _pickStartDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: parseKey(st.startDate),
      firstDate: DateTime(2024),
      lastDate: DateTime.now(),
    );
    if (picked == null) return;
    st.startDate = dateKey(picked);
    await _saveAndRefresh();
  }

  /// ডেটা ফোল্ডার থেকে আবার পড়ে। ফাইল কপি করে বা ব্যাকআপ ফেরত দিয়ে এটি চালাও।
  Future<void> _reload() async {
    Storage.resetCache();
    await repo.load();
    if (mounted) setState(() {});
    widget.onChanged();
    if (!mounted) return;
    final msg = repo.warnings.isEmpty
        ? 'Data reloaded from the data folder'
        : 'Some files could not be read: ${repo.warnings.join(', ')}';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _snack(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _pickSound() async {
    final picked = await SoundPicker.pick();
    if (picked == null) return; // বাতিল করা হলে কিছু বদলাবে না
    st.soundUri = picked;
    await _saveAndRefresh();
  }

  Future<void> _allowExact() async {
    await Notif.requestExact();
    if (mounted) setState(() {});
  }

  Future<void> _addSubject() async {
    final id = newId();
    final subject = Subject(
      id: id,
      name: 'নতুন বিষয়',
      color: kSubjectColors[repo.subjects.length % kSubjectColors.length],
    );
    repo.subjects.add(subject);
    repo.routine.add(id);
    await repo.saveAll();
    widget.onChanged();
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SubjectEditorPage(
          repo: repo,
          subject: subject,
          onChanged: widget.onChanged,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.only(bottom: 24),
          children: [
            const PageHeader(title: 'Settings'),
            _section('Appearance and reminders'),
            _panel([
              SwitchListTile(
                title: const Text('Reminder notifications', style: TextStyle(color: kText)),
                subtitle: const Text('Reminds you when today\'s minimum is not met',
                    style: TextStyle(color: kMuted, fontSize: 12)),
                value: st.notifications,
                onChanged: (v) {
                  st.notifications = v;
                  _saveAndRefresh();
                },
              ),
              ListTile(
                title: const Text('Daily minimum subjects', style: TextStyle(color: kText)),
                subtitle: Text(
                  'Reminder if fewer are ticked. Routine has ${toBn(repo.routine.length)}.',
                  style: const TextStyle(color: kMuted, fontSize: 12)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.remove_circle_outline, color: kMuted),
                      onPressed: st.minDailySubjects > 1
                          ? () {
                              st.minDailySubjects--;
                              _saveAndRefresh();
                            }
                          : null,
                    ),
                    Text(toBn(st.minDailySubjects),
                        style: const TextStyle(color: kText, fontSize: 15)),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, color: kMuted),
                      onPressed: st.minDailySubjects < 20
                          ? () {
                              st.minDailySubjects++;
                              _saveAndRefresh();
                            }
                          : null,
                    ),
                  ],
                ),
              ),
              ListTile(
                title: const Text('Notification sound', style: TextStyle(color: kText)),
                subtitle: Text(
                  st.soundUri == 'default'
                      ? 'Phone default notification sound'
                      : 'Custom sound from your phone',
                  style: const TextStyle(color: kMuted, fontSize: 12)),
                trailing: const Icon(Icons.chevron_right, color: kMuted),
                onTap: _pickSound,
              ),
              ListTile(
                leading: const Icon(Icons.notifications_active_outlined, color: kMuted),
                title: const Text('Test notification now', style: TextStyle(color: kText)),
                onTap: () async {
                  try {
                    await Notif.testNow();
                    if (mounted) _snack('Test notification sent');
                  } catch (e) {
                    if (mounted) _snack('Failed: $e');
                  }
                },
              ),
              ListTile(
                leading: const Icon(Icons.schedule, color: kMuted),
                title: const Text('Test notification in 1 minute', style: TextStyle(color: kText)),
                subtitle: const Text('Close the app after tapping, then wait',
                    style: TextStyle(color: kMuted, fontSize: 12)),
                onTap: () async {
                  try {
                    final mode = await Notif.testInOneMinute();
                    if (mounted) _snack('Scheduled using $mode');
                  } catch (e) {
                    if (mounted) _snack('Schedule failed: $e');
                  }
                },
              ),
              ListTile(
                title: const Text('Exact reminder timing', style: TextStyle(color: kText)),
                subtitle: const Text(
                  'Allow exact alarms so reminders arrive on the set time',
                  style: TextStyle(color: kMuted, fontSize: 12)),
                trailing: const Icon(Icons.chevron_right, color: kMuted),
                onTap: _allowExact,
              ),
              ListTile(
                title: const Text('Reminder time', style: TextStyle(color: kText)),
                trailing: DropdownButton<int>(
                  dropdownColor: kSurface2,
                  value: st.reminderHour,
                  underline: const SizedBox.shrink(),
                  style: const TextStyle(color: kText),
                  items: [
                    for (final h in ({...List.generate(8, (i) => 16 + i), st.reminderHour}.toList()..sort()))
                      DropdownMenuItem(value: h, child: Text('${toBn(two(h))}:${toBn('00')}')),
                  ],
                  onChanged: (v) {
                    if (v == null) return;
                    st.reminderHour = v;
                    _saveAndRefresh();
                  },
                ),
              ),
              ListTile(
                title: const Text('Tracking start date', style: TextStyle(color: kText)),
                subtitle: const Text('Discipline score counts from this day',
                    style: TextStyle(color: kMuted, fontSize: 12)),
                trailing: Text(shortDate(parseKey(st.startDate)),
                    style: const TextStyle(color: kText)),
                onTap: _pickStartDate,
              ),
            ]),
            _section('Subjects and chapters'),
            _panel([
              for (final s in repo.subjects)
                ListTile(
                  leading: CircleAvatar(radius: 6, backgroundColor: Color(s.color)),
                  title: Text(s.name, style: const TextStyle(color: kText)),
                  subtitle: Text('${toBn(s.chapters.length)} chapters',
                      style: const TextStyle(color: kMuted, fontSize: 12)),
                  trailing: const Icon(Icons.chevron_right, color: kMuted),
                  onTap: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => SubjectEditorPage(
                          repo: repo,
                          subject: s,
                          onChanged: widget.onChanged,
                        ),
                      ),
                    );
                    if (mounted) setState(() {});
                  },
                ),
              ListTile(
                leading: const Icon(Icons.add, color: kAccent),
                title: const Text('Add subject', style: TextStyle(color: kAccent)),
                onTap: _addSubject,
              ),
            ]),
            _section('Backup and export'),
            _panel([
              ListTile(
                leading: const Icon(Icons.restore, color: kMuted),
                title: const Text('Reload data from folder', style: TextStyle(color: kText)),
                subtitle: const Text('Use after restoring the JSON files into Documents/StudyPlanner',
                    style: TextStyle(color: kMuted, fontSize: 12)),
                onTap: _reload,
              ),
              ListTile(
                leading: const Icon(Icons.ios_share, color: kMuted),
                title: const Text('Share backup (JSON)', style: TextStyle(color: kText)),
                subtitle: const Text('Save to Google Drive or any app',
                    style: TextStyle(color: kMuted, fontSize: 12)),
                onTap: () async {
                  await shareBackup();
                },
              ),
              ListTile(
                leading: const Icon(Icons.table_chart_outlined, color: kMuted),
                title: const Text('Export progress (CSV)', style: TextStyle(color: kText)),
                subtitle: const Text('Opens in Excel',
                    style: TextStyle(color: kMuted, fontSize: 12)),
                onTap: () async {
                  await exportProgressCsv(repo);
                },
              ),
            ]),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
              child: Text(
                'Data folder: $kDataFolder\nData stays here even after the app is uninstalled.',
                style: const TextStyle(color: kMuted, fontSize: 11),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 8),
        child: Text(t, style: const TextStyle(color: kMuted, fontSize: 13)),
      );

  Widget _panel(List<Widget> children) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Panel(
          padding: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: children,
          ),
        ),
      );
}

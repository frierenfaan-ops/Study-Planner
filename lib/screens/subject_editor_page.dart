import 'package:flutter/material.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../data/app_repository.dart';
import '../models/models.dart';

/// বিষয়ের নাম, রং, অধ্যায় যোগ/বদল/মুছে ফেলা।
class SubjectEditorPage extends StatefulWidget {
  final AppRepository repo;
  final Subject subject;
  final VoidCallback onChanged;

  const SubjectEditorPage({
    super.key,
    required this.repo,
    required this.subject,
    required this.onChanged,
  });

  @override
  State<SubjectEditorPage> createState() => _SubjectEditorPageState();
}

class _SubjectEditorPageState extends State<SubjectEditorPage> {
  late final TextEditingController _name =
      TextEditingController(text: widget.subject.name);

  Subject get s => widget.subject;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _confirmDeleteChapter(Chapter c) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: Text('Delete ${c.name}?', style: const TextStyle(color: kText)),
        content: const Text('Its progress will be removed too.',
            style: TextStyle(color: kMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: kBad)),
          ),
        ],
      ),
    );
    if (ok == true) await _deleteChapter(c);
  }

  Future<void> _commit(VoidCallback change) async {
    change();
    await widget.repo.saveAll();
    widget.onChanged();
    if (mounted) setState(() {});
  }

  Future<String?> _askText(String title, String initial) {
    final c = TextEditingController(text: initial);
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: Text(title, style: const TextStyle(color: kText)),
        content: TextField(
          controller: c,
          autofocus: true,
          style: const TextStyle(color: kText),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, c.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _addChapter() async {
    final name = await _askText('New chapter', '');
    if (name == null || name.isEmpty) return;
    await _commit(() => s.chapters.add(Chapter(id: newId(), name: name)));
  }

  Future<void> _renameChapter(Chapter c) async {
    final name = await _askText('Rename chapter', c.name);
    if (name == null || name.isEmpty) return;
    await _commit(() => c.name = name);
  }

  Future<void> _deleteChapter(Chapter c) async {
    await _commit(() => widget.repo.removeChapter(s.id, c.id));
  }

  Future<void> _deleteSubject() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: kSurface,
        title: const Text('Delete subject?', style: TextStyle(color: kText)),
        content: const Text('এই বিষয়ের সব অধ্যায় ও অগ্রগতি মুছে যাবে।',
            style: TextStyle(color: kMuted)),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete', style: TextStyle(color: kBad)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    widget.repo.removeSubject(s.id);
    await widget.repo.saveAll();
    widget.onChanged();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: kBg,
      appBar: AppBar(
        title: const Text('Edit subject'),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_outline, color: kBad),
            onPressed: _deleteSubject,
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addChapter,
        backgroundColor: kAccent,
        foregroundColor: kBg,
        child: const Icon(Icons.add),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('Subject name', style: TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 6),
          TextField(
            controller: _name,
            style: const TextStyle(color: kText),
            decoration: InputDecoration(
              filled: true,
              fillColor: kSurface,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: kBorder),
              ),
            ),
            onChanged: (v) {
              if (v.trim().isNotEmpty) _commit(() => s.name = v.trim());
            },
          ),
          const SizedBox(height: 16),
          const Text('Colour', style: TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            children: [
              for (final c in kSubjectColors)
                GestureDetector(
                  onTap: () => _commit(() => s.color = c),
                  child: CircleAvatar(
                    radius: 14,
                    backgroundColor: Color(c),
                    child: s.color == c
                        ? const Icon(Icons.check, size: 16, color: kBg)
                        : null,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text('Chapters (${toBn(s.chapters.length)})',
              style: const TextStyle(color: kMuted, fontSize: 12)),
          const SizedBox(height: 6),
          for (final c in s.chapters)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              decoration: BoxDecoration(
                color: kSurface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: kBorder),
              ),
              child: ListTile(
                title: Text(c.name, style: const TextStyle(color: kText)),
                onTap: () => _renameChapter(c),
                trailing: IconButton(
                  icon: const Icon(Icons.close, color: kMuted, size: 18),
                  onPressed: () => _confirmDeleteChapter(c),
                ),
              ),
            ),
          const SizedBox(height: 60),
        ],
      ),
    );
  }
}

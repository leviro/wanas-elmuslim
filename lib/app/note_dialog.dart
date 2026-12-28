import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';

/// Lets the user record a remark about an ayah, a dhikr or a hadith while
/// reviewing.
///
/// [ref] is `quran <surah>:<ayah>`, `dhikr <id>` or `hadith <book> <number>`.
Future<void> showNoteDialog(BuildContext context, String ref) async {
  final user = AppScope.of(context).user;
  final messenger = ScaffoldMessenger.of(context);
  final text = await showDialog<String>(
    context: context,
    builder: (_) => const _NoteDialog(),
  );
  if (text == null || text.isEmpty) return;
  await user.addNote(ref, text);
  messenger.showSnackBar(
    const SnackBar(content: Text('حُفظت الملاحظة. تجدها في الإعدادات.')),
  );
}

class _NoteDialog extends StatefulWidget {
  const _NoteDialog();

  @override
  State<_NoteDialog> createState() => _NoteDialogState();
}

class _NoteDialogState extends State<_NoteDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('ملاحظة مراجعة'),
    content: TextField(
      controller: _text,
      autofocus: true,
      minLines: 2,
      maxLines: 5,
      decoration: const InputDecoration(labelText: 'ما الذي يحتاج تصحيحاً؟'),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('إلغاء'),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(_text.text.trim()),
        child: const Text('حفظ'),
      ),
    ],
  );
}

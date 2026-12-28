import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'device.dart';

/// Lets the user report a mistake in a dhikr or a hadith to the developer.
///
/// [ref] names the place, such as `dhikr <id>` or `nawawi <number>`, and
/// [text] is what was shown there.
Future<void> showReportDialog(
  BuildContext context, {
  required String ref,
  String text = '',
}) async {
  final send = AppScope.of(context).report;
  final messenger = ScaffoldMessenger.of(context);
  final sent = await showDialog<bool>(
    context: context,
    builder: (_) => _ReportDialog(
      send: (message) async => send((
        ref: ref,
        message: message,
        excerpt: text.length > 280 ? '${text.substring(0, 280)}…' : text,
        version: await appVersion(),
      )),
    ),
  );
  if (sent ?? false) {
    messenger.showSnackBar(
      const SnackBar(content: Text('وصلنا بلاغك، جزاك الله خيرًا.')),
    );
  }
}

class _ReportDialog extends StatefulWidget {
  const _ReportDialog({required this.send});

  final Future<bool> Function(String message) send;

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _text = TextEditingController();
  bool _sending = false;
  bool _failed = false;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    if (message.length < 3) return;
    setState(() {
      _sending = true;
      _failed = false;
    });
    final sent = await widget.send(message);
    if (!mounted) return;
    if (sent) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _sending = false;
      _failed = true;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AlertDialog(
      scrollable: true,
      title: const Text('إبلاغ عن خطأ'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          TextField(
            controller: _text,
            autofocus: true,
            minLines: 2,
            maxLines: 5,
            maxLength: 1000,
            decoration: const InputDecoration(
              labelText: 'ما الخطأ؟',
              counterText: '',
            ),
          ),
          Text(
            'يصل المطوّرَ نصُّ بلاغك ومكان المحتوى فقط، دون اسمك أو أي بيانات '
            'عنك.',
            style: theme.textTheme.bodySmall,
          ),
          if (_failed)
            Text(
              'تعذّر الإرسال. تأكد من الإنترنت ثم أعد المحاولة.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          onPressed: _sending ? null : _send,
          child: Text(_sending ? 'جارٍ الإرسال…' : 'إرسال'),
        ),
      ],
    );
  }
}

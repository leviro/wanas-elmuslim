/// How to put the app's widgets on the home screen.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/widget_sync.dart';
import '../../core/dates.dart';
import '../../theme/app_theme.dart';

const List<({String kind, String title, String detail})> _widgets = [
  (kind: 'prayer', title: 'مواقيت اليوم', detail: 'الصلاة القادمة والأوقات'),
  (kind: 'next', title: 'الصلاة القادمة', detail: 'مربع صغير بالعد التنازلي'),
  (
    kind: 'iqama',
    title: 'الصلاة والإقامة',
    detail: 'شريط ٤×١ بالأذان والإقامة',
  ),
  (kind: 'tasks', title: 'مهام اليوم', detail: 'علّم مهامك من الشاشة الرئيسية'),
  (kind: 'links', title: 'وصول سريع', detail: 'القرآن والأذكار والسبحة'),
];

/// The steps work on every phone, so they are always shown. The add buttons
/// appear only where asking the launcher is known to work.
const List<String> _steps = [
  'اضغط مطولاً على مكان فارغ في الشاشة الرئيسية.',
  'اختر «الويدجت» (Widgets).',
  'ابحث عن «ونس المسلم».',
  'اسحب الويدجت إلى المكان الذي تريده.',
];

Future<void> showWidgetGuide(BuildContext context) async {
  final bool canPin = await canPinWidgets();
  if (!context.mounted) return;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => WidgetGuide(canPin: canPin),
  );
}

class WidgetGuide extends StatelessWidget {
  const WidgetGuide({super.key, required this.canPin});

  final bool canPin;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppColors extra = AppColors.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('أضف ويدجت', style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          for (int i = 0; i < _steps.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${arabicDigits(i + 1)}.',
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: extra.accent,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_steps[i], style: theme.textTheme.bodyMedium),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          for (final item in _widgets)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.title),
              subtitle: Text(item.detail),
              trailing: canPin
                  ? TextButton(
                      onPressed: () async {
                        Navigator.of(context).pop();
                        await pinWidget(item.kind);
                      },
                      child: const Text('أضف'),
                    )
                  : null,
            ),
        ],
      ),
    );
  }
}

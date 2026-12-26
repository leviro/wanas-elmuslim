import 'package:flutter/services.dart' show Clipboard, ClipboardData;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/platform.dart';
import '../../data/app_settings.dart';
import '../../data/companion.dart';
import '../../data/quran_models.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import '../popup/popup_settings_screen.dart';
import '../reminders/reminders_screen.dart';
import 'widget_guide.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _copyText(BuildContext context, String text, String done) async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: text));
    messenger.showSnackBar(SnackBar(content: Text(done)));
  }

  Future<void> _confirmDeleteAll(BuildContext context) async {
    final user = AppScope.of(context).user;
    final messenger = ScaffoldMessenger.of(context);
    final scheme = Theme.of(context).colorScheme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('حذف كل البيانات؟'),
        content: const Text(
          'سيتم حذف كل بياناتك المحلية نهائياً. لا يمكن التراجع عن هذا الإجراء.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: scheme.error),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await user.deleteEverything();
    messenger.showSnackBar(const SnackBar(content: Text('حُذفت كل البيانات.')));
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final appColors = AppColors.of(context);
    final user = scope.user;

    return Scaffold(
      appBar: AppBar(title: const Text('الإعدادات')),
      // Built whole rather than lazily: a section rebuilt while scrolling
      // changed the page height and made it jump.
      body: ListenableBuilder(
        listenable: user,
        builder: (context, _) => SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Card(
                child: ListTile(
                  leading: const Icon(Icons.alarm_rounded),
                  title: const Text('الأذان والتذكيرات'),
                  subtitle: const Text('طريقة التنبيه ومواعيد الأذكار'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const RemindersScreen(),
                    ),
                  ),
                ),
              ),
              // Widgets and the floating reminder are Android only.
              if (!isIos) ...[
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.widgets_outlined),
                    title: const Text('ويدجت الشاشة الرئيسية'),
                    subtitle: const Text('المواقيت والوصول السريع'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => showWidgetGuide(context),
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.picture_in_picture_alt_outlined),
                    title: const Text('تذكير الذكر العائم'),
                    subtitle: const Text('تسبيح يظهر فوق التطبيقات'),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const PopupSettingsScreen(),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Card(
                child: ListTile(
                  leading: const Icon(Icons.person_outline_rounded),
                  title: const Text('متابعة الصلاة لـ'),
                  subtitle: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: SegmentedButton<Gender>(
                      emptySelectionAllowed: true,
                      showSelectedIcon: false,
                      segments: const [
                        ButtonSegment(value: Gender.man, label: Text('رجل')),
                        ButtonSegment(
                          value: Gender.woman,
                          label: Text('امرأة'),
                        ),
                      ],
                      selected: {?user.gender},
                      onSelectionChanged: (picked) {
                        if (picked.isNotEmpty) user.setGender(picked.first);
                      },
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'المظهر',
                icon: Icons.palette_outlined,
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: SegmentedButton<ThemeMode>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(
                        value: ThemeMode.system,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('النظام'),
                        ),
                      ),
                      ButtonSegment(
                        value: ThemeMode.light,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('فاتح'),
                        ),
                      ),
                      ButtonSegment(
                        value: ThemeMode.dark,
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text('داكن'),
                        ),
                      ),
                    ],
                    selected: {user.themeMode},
                    onSelectionChanged: (selected) =>
                        user.setThemeMode(selected.first),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'ألوان التجويد',
                icon: Icons.color_lens_outlined,
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    SwitchListTile(
                      title: const Text('إظهار ألوان التجويد'),
                      value: user.tajweedEnabled,
                      onChanged: user.setTajweedEnabled,
                    ),
                    if (user.tajweedEnabled)
                      Padding(
                        padding: const EdgeInsets.only(
                          left: 16,
                          right: 16,
                          bottom: 16,
                        ),
                        child: Column(
                          children: [
                            for (final group in TajweedGroup.values)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 14,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        color:
                                            appColors.tajweed[group] ??
                                            scheme.onSurface,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        group.arabicName,
                                        style: theme.textTheme.bodyMedium,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'حجم الخط',
                icon: Icons.format_size_rounded,
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'حجم خط القراءة',
                              style: theme.textTheme.titleMedium,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHigh,
                              borderRadius: BorderRadius.circular(
                                AppRadii.pill,
                              ),
                            ),
                            child: Text(
                              arabicDigits(user.readingFontSize.round()),
                              style: theme.textTheme.labelLarge?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      Slider(
                        value: user.readingFontSize,
                        min: 18,
                        max: 40,
                        divisions: 22,
                        label: arabicDigits(user.readingFontSize.round()),
                        onChanged: user.setReadingFontSize,
                      ),
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: scheme.surface,
                          borderRadius: BorderRadius.circular(AppRadii.tile),
                          border: Border.all(color: scheme.outlineVariant),
                        ),
                        child: Text(
                          'معاينة حجم الخط',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            fontSize: user.readingFontSize,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'ملاحظات المراجعة',
                icon: Icons.sticky_note_2_outlined,
              ),
              const SizedBox(height: 12),
              FutureBuilder<List<ReviewNote>>(
                future: user.notes(),
                builder: (context, snapshot) {
                  final notes = snapshot.data ?? const <ReviewNote>[];
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      !snapshot.hasData) {
                    return const Padding(
                      padding: EdgeInsets.all(16),
                      child: Center(child: CircularProgressIndicator()),
                    );
                  }
                  if (notes.isEmpty) {
                    return Card(
                      child: Padding(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          'لا ملاحظات.',
                          style: theme.textTheme.bodyLarge?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final note in notes)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          note.ref,
                                          style: theme.textTheme.labelMedium
                                              ?.copyWith(
                                                color: scheme.onSurfaceVariant,
                                              ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          note.text,
                                          style: theme.textTheme.bodyLarge,
                                        ),
                                      ],
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'حذف',
                                    icon: const Icon(Icons.delete_outline),
                                    onPressed: () => user.deleteNote(note.id),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      OutlinedButton.icon(
                        onPressed: () => _copyText(
                          context,
                          [
                            for (final note in notes)
                              '${note.ref}: ${note.text}',
                          ].join('\n'),
                          'نُسخت الملاحظات إلى الحافظة.',
                        ),
                        icon: const Icon(Icons.content_copy_outlined),
                        label: const Text('نسخ كل الملاحظات'),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'البيانات',
                icon: Icons.storage_outlined,
              ),
              const SizedBox(height: 12),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.content_copy_outlined),
                      title: const Text('تصدير كل البيانات'),
                      subtitle: const Text(
                        'نسخ كل البيانات إلى الحافظة بصيغة JSON',
                      ),
                      onTap: () async {
                        final json = await user.exportJson();
                        if (!context.mounted) return;
                        await _copyText(
                          context,
                          json,
                          'نُسخت البيانات إلى الحافظة.',
                        );
                      },
                    ),
                    Divider(height: 1, color: scheme.outlineVariant),
                    ListTile(
                      leading: Icon(Icons.delete_outline, color: scheme.error),
                      title: Text(
                        'حذف كل البيانات',
                        style: TextStyle(color: scheme.error),
                      ),
                      onTap: () => _confirmDeleteAll(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'مصادر المحتوى',
                icon: Icons.menu_book_outlined,
              ),
              const SizedBox(height: 12),
              for (final dataset in scope.manifest.datasets)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      // Titles and license names are in English.
                      child: Column(
                        textDirection: TextDirection.ltr,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            dataset.title,
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            dataset.attribution,
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            dataset.license,
                            textDirection: TextDirection.ltr,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                child: Text(
                  'معتمد من المالك مبدئياً — لا توجد مراجعة علمية مستقلة.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: ListTile(
                  title: const Text('تراخيص مفتوحة المصدر'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'ونس المسلم',
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const SectionHeader(
                title: 'الخصوصية',
                icon: Icons.verified_user_outlined,
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'يعمل التطبيق دون اتصال بالإنترنت.',
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 8),
                      Text('لا يوجد حساب.', style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 8),
                      Text('لا يوجد تتبّع.', style: theme.textTheme.bodyLarge),
                      const SizedBox(height: 8),
                      Text(
                        'يُستخدم الموقع على جهازك فقط لحساب أوقات الصلاة، ولا يُرسل خارجه.',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The reader's options sheet and dialogs.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../core/platform.dart';
import '../../data/app_settings.dart';
import '../../data/quran_models.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';

enum ReaderSheetAction { goToPage, legend }

const _viewModes = [
  (
    mode: QuranViewMode.madani,
    label: 'مصحف المدينة',
    icon: Icons.menu_book_outlined,
  ),
  (
    mode: QuranViewMode.page,
    label: 'مصحف التجويد',
    icon: Icons.palette_outlined,
  ),
  (
    mode: QuranViewMode.list,
    label: 'آيات متتالية',
    icon: Icons.view_agenda_outlined,
  ),
];

/// Themed bottom sheet for switching view mode, toggling tajweed colours,
/// jumping to a page, or viewing the tajweed legend.
Future<ReaderSheetAction?> showReaderOptionsSheet(
  BuildContext context, {
  required UserStore user,
  required QuranViewMode Function() currentMode,
}) => showModalBottomSheet<ReaderSheetAction>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheet) => ValueListenableBuilder(
    valueListenable: user.settingsRevision,
    builder: (context, _, _) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final extra = AppColors.of(context);
      final active = currentMode();
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(
                  'طريقة العرض',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: extra.muted,
                  ),
                ),
              ),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < _viewModes.length; i++) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ViewModeCard(
                          label: _viewModes[i].label,
                          icon: _viewModes[i].icon,
                          selected: _viewModes[i].mode == active,
                          onTap: () {
                            user.setQuranViewMode(_viewModes[i].mode);
                            Navigator.of(sheet).pop();
                          },
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (active != QuranViewMode.list) ...[
                const SizedBox(height: 16),
                Text(
                  'اتجاه القراءة',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: extra.muted,
                  ),
                ),
                const SizedBox(height: 8),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _ViewModeCard(
                          label: 'أفقي',
                          icon: Icons.swap_horiz,
                          selected:
                              user.quranReadingDirection ==
                              QuranReadingDirection.horizontal,
                          onTap: () {
                            user.setQuranReadingDirection(
                              QuranReadingDirection.horizontal,
                            );
                            Navigator.of(sheet).pop();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _ViewModeCard(
                          label: 'رأسي متصل',
                          icon: Icons.swap_vert,
                          selected:
                              user.quranReadingDirection ==
                              QuranReadingDirection.vertical,
                          onTap: () {
                            user.setQuranReadingDirection(
                              QuranReadingDirection.vertical,
                            );
                            Navigator.of(sheet).pop();
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              const Divider(height: 1),
              const SizedBox(height: 4),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                secondary: Icon(
                  Icons.color_lens_outlined,
                  color: scheme.primary,
                ),
                title: const Text('ألوان التجويد'),
                value: user.tajweedEnabled,
                onChanged: user.setTajweedEnabled,
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const Icon(Icons.find_in_page_outlined),
                title: const Text('الانتقال إلى صفحة'),
                onTap: () =>
                    Navigator.of(sheet).pop(ReaderSheetAction.goToPage),
              ),
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                leading: const Icon(Icons.info_outline),
                title: const Text('دليل ألوان التجويد'),
                onTap: () => Navigator.of(sheet).pop(ReaderSheetAction.legend),
              ),
            ],
          ),
        ),
      );
    },
  ),
);

class _ViewModeCard extends StatelessWidget {
  const _ViewModeCard({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = selected
        ? scheme.primaryContainer
        : scheme.surfaceContainer;
    final foreground = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    final border = selected ? scheme.primary : scheme.outlineVariant;

    return Semantics(
      button: true,
      selected: selected,
      child: TactilePress(
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.tile),
            side: BorderSide(color: border, width: selected ? 1.5 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 72),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(icon, size: 22, color: foreground),
                    const SizedBox(height: 6),
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: foreground,
                        fontWeight: selected
                            ? FontWeight.w700
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reader settings bottom sheet: hide control bars, volume key paging
/// (Android only), and the 3 saved reading position slots ("علامات الموضع").
///
/// Returns a page number when the user taps a saved marker to jump to it.
Future<int?> showReaderSettingsSheet(
  BuildContext context, {
  required UserStore user,
  required int currentPage,
  required int? currentSurah,
  required String currentSurahName,
  required String Function(ReadingMarker marker) markerSurahName,
}) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (sheet) => ValueListenableBuilder(
    valueListenable: user.settingsRevision,
    builder: (context, _, _) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final extra = AppColors.of(context);
      final markers = user.readingMarkers;

      Future<void> saveSlot(int slot) => user.setReadingMarker(
        slot,
        ReadingMarker(
          slot: slot,
          page: currentPage,
          surah: currentSurah,
          surahName: currentSurahName,
        ),
      );

      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'إعدادات المصحف',
                  style: theme.textTheme.titleLarge,
                ),
              ),
              SwitchListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                secondary: Icon(
                  Icons.visibility_off_outlined,
                  color: scheme.primary,
                ),
                title: const Text('إخفاء شريط التحكم'),
                subtitle: const Text('اضغط على الصفحة لإظهاره مرة أخرى'),
                value: user.readerControlsHidden,
                onChanged: user.setReaderControlsHidden,
              ),
              if (!isIos)
                SwitchListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                  secondary: Icon(
                    Icons.volume_up_outlined,
                    color: scheme.primary,
                  ),
                  title: const Text('التصفح بمفاتيح الصوت'),
                  subtitle: const Text('خفض الصوت للتالية، ورفعه للسابقة'),
                  value: user.volumeKeyPaging,
                  onChanged: user.setVolumeKeyPaging,
                ),
              const SizedBox(height: 8),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Text(
                'علامات الموضع',
                style: theme.textTheme.titleSmall?.copyWith(color: extra.muted),
              ),
              const SizedBox(height: 8),
              for (var slot = 0; slot < kReadingMarkerSlots; slot++) ...[
                if (slot > 0) const SizedBox(height: 8),
                _ReadingMarkerSlotCard(
                  slot: slot,
                  marker: markers[slot],
                  currentPage: currentPage,
                  surahName: markers[slot] == null
                      ? ''
                      : markerSurahName(markers[slot]!),
                  onJump: markers[slot] == null
                      ? null
                      : () => Navigator.of(sheet).pop(markers[slot]!.page),
                  onSave: () => saveSlot(slot),
                  onDelete: markers[slot] == null
                      ? null
                      : () => user.clearReadingMarker(slot),
                ),
              ],
            ],
          ),
        ),
      );
    },
  ),
);

class _ReadingMarkerSlotCard extends StatelessWidget {
  const _ReadingMarkerSlotCard({
    required this.slot,
    required this.marker,
    required this.currentPage,
    required this.surahName,
    required this.onJump,
    required this.onSave,
    required this.onDelete,
  });

  final int slot;
  final ReadingMarker? marker;
  final int currentPage;
  final String surahName;
  final VoidCallback? onJump;
  final VoidCallback onSave;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final slotLabel = arabicDigits(slot + 1);
    final saved = marker;

    if (saved == null) {
      return Card(
        key: ValueKey('reading-marker-slot-$slot'),
        child: InkWell(
          onTap: onSave,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                _SlotBadge(label: slotLabel, filled: false),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'موضع $slotLabel',
                        style: theme.textTheme.titleSmall,
                      ),
                      Text(
                        'حفظ الصفحة الحالية (${arabicDigits(currentPage)})',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: extra.muted,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(Icons.add_circle_outline, color: scheme.primary),
              ],
            ),
          ),
        ),
      );
    }

    final title = surahName.isEmpty
        ? 'صفحة ${arabicDigits(saved.page)}'
        : 'سورة $surahName';
    return Card(
      key: ValueKey('reading-marker-slot-$slot'),
      child: InkWell(
        onTap: onJump,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 8, 12, 8),
          child: Row(
            children: [
              _SlotBadge(label: slotLabel, filled: true),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    Text(
                      'صفحة ${arabicDigits(saved.page)}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: extra.muted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'حفظ الصفحة الحالية في موضع $slotLabel',
                icon: const Icon(Icons.bookmark_add_outlined),
                onPressed: onSave,
              ),
              IconButton(
                tooltip: 'حذف موضع $slotLabel',
                icon: const Icon(Icons.delete_outline),
                onPressed: onDelete,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SlotBadge extends StatelessWidget {
  const _SlotBadge({required this.label, required this.filled});

  final String label;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        color: filled ? scheme.primaryContainer : scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: Theme.of(context).textTheme.labelLarge?.copyWith(
              color: filled
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ),
    );
  }
}

/// Asks for a mushaf page number. Null when cancelled.
Future<int?> showPageNumberDialog(BuildContext context) => showDialog<int>(
  context: context,
  builder: (_) => const _PageNumberDialog(),
);

/// Accepts Arabic-Indic, Persian and Latin digits.
int? _parsePage(String input) {
  final latin = input.trim().replaceAllMapped(RegExp('[٠-٩۰-۹]'), (m) {
    final code = m[0]!.codeUnitAt(0);
    return '${code - (code >= 0x06F0 ? 0x06F0 : 0x0660)}';
  });
  final page = int.tryParse(latin);
  return page != null && page >= 1 && page <= kMushafPageCount ? page : null;
}

class _PageNumberDialog extends StatefulWidget {
  const _PageNumberDialog();

  @override
  State<_PageNumberDialog> createState() => _PageNumberDialogState();
}

class _PageNumberDialogState extends State<_PageNumberDialog> {
  final _text = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    final page = _parsePage(_text.text);
    if (page == null) {
      setState(
        () => _error = 'اكتب رقماً من ١ إلى ${arabicDigits(kMushafPageCount)}',
      );
      return;
    }
    Navigator.of(context).pop(page);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('الانتقال إلى صفحة'),
    content: TextField(
      controller: _text,
      autofocus: true,
      keyboardType: TextInputType.number,
      onSubmitted: (_) => _submit(),
      decoration: InputDecoration(
        labelText: 'رقم الصفحة',
        errorText: _error,
        errorMaxLines: 3,
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('إلغاء'),
      ),
      FilledButton(onPressed: _submit, child: const Text('انتقال')),
    ],
  );
}

Future<void> showTajweedLegend(BuildContext context) => showDialog<void>(
  context: context,
  builder: (dialog) {
    final colors = AppColors.of(dialog).tajweed;
    return AlertDialog(
      scrollable: true,
      title: const Text('ألوان التجويد'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final group in TajweedGroup.values)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                children: [
                  Icon(Icons.circle, size: 16, color: colors[group]),
                  const SizedBox(width: 12),
                  Expanded(child: Text(group.arabicName)),
                ],
              ),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialog).pop(),
          child: const Text('إغلاق'),
        ),
      ],
    );
  },
);

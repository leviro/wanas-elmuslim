import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../data/tasks.dart';
import '../../theme/app_theme.dart';

const List<PrayerKind> _prayers = [
  PrayerKind.fajr,
  PrayerKind.dhuhr,
  PrayerKind.asr,
  PrayerKind.maghrib,
  PrayerKind.isha,
];

const List<int> _tasbihCounts = [33, 100, 500, 1000];

/// Days a hadith of the Forty may stay on the list.
const List<(int, String)> _nawawiPaces = [
  (1, 'حديث كل يوم'),
  (2, 'كل يومين'),
  (3, 'كل ٣ أيام'),
  (7, 'كل أسبوع'),
];

/// Weekdays in Saturday-first order, matching Arabic calendar convention.
const List<(int weekday, String label)> _weekdays = [
  (DateTime.saturday, 'السبت'),
  (DateTime.sunday, 'الأحد'),
  (DateTime.monday, 'الإثنين'),
  (DateTime.tuesday, 'الثلاثاء'),
  (DateTime.wednesday, 'الأربعاء'),
  (DateTime.thursday, 'الخميس'),
  (DateTime.friday, 'الجمعة'),
];

String _weekdaysSummary(Set<int> selected) {
  if (selected.length == 7) return 'يومياً';
  return [
    for (final (day, label) in _weekdays)
      if (selected.contains(day)) label,
  ].join('، ');
}

/// Day order for the saved list: morning things first, sleep last.
int _order(TaskDef task) => switch (task.kind) {
  TaskKind.morningAdhkar => 12,
  TaskKind.prayer => switch (task.prayer) {
    PrayerKind.fajr => 10,
    PrayerKind.dhuhr => 30,
    PrayerKind.asr => 40,
    PrayerKind.maghrib => 60,
    PrayerKind.isha => 70,
    _ => 35,
  },
  TaskKind.afterPrayerAdhkar => switch (task.prayer) {
    PrayerKind.fajr => 11,
    PrayerKind.dhuhr => 31,
    PrayerKind.asr => 41,
    PrayerKind.maghrib => 61,
    PrayerKind.isha => 71,
    _ => 36,
  },
  TaskKind.adhkar => 20,
  TaskKind.quran => 25,
  TaskKind.nawawi => 26,
  TaskKind.tasbih => 35,
  TaskKind.eveningAdhkar => 50,
  TaskKind.custom => 80,
  TaskKind.sleepAdhkar => 90,
};

List<TaskDef> _sorted(List<TaskDef> tasks) {
  final indexed = tasks.indexed.toList()
    ..sort((a, b) {
      final byOrder = _order(a.$2).compareTo(_order(b.$2));
      return byOrder != 0 ? byOrder : a.$1.compareTo(b.$1);
    });
  return [for (final entry in indexed) entry.$2];
}

class TaskSetupScreen extends StatelessWidget {
  const TaskSetupScreen({super.key});

  Future<void> _save(BuildContext context, List<TaskDef> tasks) =>
      AppScope.of(context).user.setTasks(_sorted(tasks));

  Future<void> _setTask(BuildContext context, TaskDef def, bool on) async {
    final tasks = AppScope.of(context).user.tasks;
    await _save(
      context,
      on
          ? [...tasks, if (!tasks.any((t) => t.id == def.id)) def]
          : [
              for (final t in tasks)
                if (t.id != def.id) t,
            ],
    );
  }

  Future<void> _replaceTask(BuildContext context, TaskDef def) async {
    final tasks = AppScope.of(context).user.tasks;
    await _save(context, [for (final t in tasks) t.id == def.id ? def : t]);
  }

  /// The hadith being learnt stays; only how long each one lasts changes.
  Future<void> _changePace(BuildContext context, TaskDef task, int days) async {
    if (task.target == days) return;
    final scope = AppScope.of(context);
    final today = logicalDay(scope.user.prayerConfig, scope.clock());
    final current = await scope.user.nawawiHadith(task, today);
    if (!context.mounted) return;
    await _replaceTask(
      context,
      task.copyWith(
        number: current - 1,
        target: days,
        since: formatLocalDay(today),
      ),
    );
  }

  Future<void> _openCategoryPicker(BuildContext context) async {
    final scope = AppScope.of(context);
    final categories = await scope.adhkar.categories();
    if (!context.mounted) return;
    final tasks = scope.user.tasks;
    final covered = <String>{
      if (tasks.any((t) => t.kind == TaskKind.morningAdhkar)) 'morning',
      if (tasks.any((t) => t.kind == TaskKind.eveningAdhkar)) 'evening',
      if (tasks.any((t) => t.kind == TaskKind.sleepAdhkar)) 'before_sleep',
      if (tasks.any((t) => t.kind == TaskKind.afterPrayerAdhkar))
        'after_prayer',
    };
    final pickedIds = {
      for (final t in tasks)
        if (t.kind == TaskKind.adhkar) t.category,
    };
    final available = [
      for (final c in categories)
        if (!(c.seed != null && covered.contains(c.seed)) &&
            !pickedIds.contains(c.id))
          c,
    ];
    final picked = await showModalBottomSheet<AdhkarCategory>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => _CategoryPickerSheet(categories: available),
    );
    if (picked == null || !context.mounted) return;
    await _setTask(
      context,
      TaskDef(TaskKind.adhkar, category: picked.id, title: picked.title),
      true,
    );
  }

  Future<void> _openCustomDialog(
    BuildContext context, {
    TaskDef? existing,
  }) async {
    final result = await showDialog<({String title, Set<int> weekdays})>(
      context: context,
      builder: (_) => _CustomTaskDialog(existing: existing),
    );
    if (result == null || !context.mounted) return;
    final user = AppScope.of(context).user;
    final tasks = user.tasks;
    if (existing == null) {
      final number = await user.nextCustomTaskNumber();
      if (!context.mounted) return;
      await _save(context, [
        ...tasks,
        TaskDef(
          TaskKind.custom,
          number: number,
          title: result.title,
          weekdays: result.weekdays,
        ),
      ]);
    } else {
      await _replaceTask(
        context,
        existing.copyWith(title: result.title, weekdays: result.weekdays),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final colors = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('مهامي')),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (context, _) {
          final tasks = scope.user.tasks;
          TaskDef? taskOf(bool Function(TaskDef) test) {
            for (final t in tasks) {
              if (test(t)) return t;
            }
            return null;
          }

          final sleep = taskOf((t) => t.kind == TaskKind.sleepAdhkar);
          final quran = taskOf((t) => t.kind == TaskKind.quran);
          final tasbih = taskOf((t) => t.kind == TaskKind.tasbih);
          final nawawi = taskOf((t) => t.kind == TaskKind.nawawi);
          final afterPrayers = {
            for (final t in tasks)
              if (t.kind == TaskKind.afterPrayerAdhkar) t.prayer!,
          };
          final adhkarTasks = [
            for (final t in tasks)
              if (t.kind == TaskKind.adhkar) t,
          ];
          final customTasks = [
            for (final t in tasks)
              if (t.kind == TaskKind.custom) t,
          ];

          Widget section(String title, Widget child) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionHeader(title: title),
              const SizedBox(height: 8),
              child,
            ],
          );

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              section(
                'الفرائض',
                const Card(
                  child: ListTile(
                    leading: Icon(Icons.lock_outline_rounded),
                    title: Text('الصلوات الخمس وأذكار الصباح والمساء'),
                    subtitle: Text('ثابتة في قائمتك كل يوم'),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              section(
                'أذكار مستحبة',
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SwitchRow(
                        title: 'أذكار النوم',
                        value: sleep != null,
                        onChanged: (on) => _setTask(
                          context,
                          const TaskDef(TaskKind.sleepAdhkar),
                          on,
                        ),
                      ),
                      const Divider(height: 1),
                      _ChipGroup(
                        title: 'أذكار بعد الصلاة',
                        selected: afterPrayers,
                        onToggle: (prayer, on) => _setTask(
                          context,
                          TaskDef(TaskKind.afterPrayerAdhkar, prayer: prayer),
                          on,
                        ),
                      ),
                      for (final task in adhkarTasks) ...[
                        const Divider(height: 1),
                        _RemovableRow(
                          title: task.title,
                          onRemove: () => _setTask(context, task, false),
                        ),
                      ],
                      const Divider(height: 1),
                      _AddRow(
                        title: 'أضف باباً من الأذكار',
                        onTap: () => _openCategoryPicker(context),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              section(
                'القرآن',
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SwitchRow(
                        title: 'ورد القرآن',
                        subtitle: quran?.label,
                        value: quran != null,
                        onChanged: (on) => _setTask(
                          context,
                          TaskDef(TaskKind.quran, target: quran?.target ?? 2),
                          on,
                        ),
                      ),
                      if (quran != null) ...[
                        const Divider(height: 1),
                        _StepperRow(
                          value: quran.target,
                          onChanged: (target) => _replaceTask(
                            context,
                            quran.copyWith(target: target),
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              section(
                'الأربعون النووية',
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SwitchRow(
                        title: 'حديث في قائمة اليوم',
                        value: nawawi != null,
                        onChanged: (on) => _setTask(
                          context,
                          TaskDef(
                            TaskKind.nawawi,
                            target: 1,
                            since: formatLocalDay(
                              logicalDay(
                                scope.user.prayerConfig,
                                scope.clock(),
                              ),
                            ),
                          ),
                          on,
                        ),
                      ),
                      if (nawawi != null) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final (days, label) in _nawawiPaces)
                                _ChoiceChip(
                                  label: label,
                                  selected: nawawi.target == days,
                                  onTap: () =>
                                      _changePace(context, nawawi, days),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              section(
                'السبحة',
                Card(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SwitchRow(
                        title: 'تتبع السبحة',
                        subtitle: tasbih?.label,
                        value: tasbih != null,
                        onChanged: (on) => _setTask(
                          context,
                          TaskDef(
                            TaskKind.tasbih,
                            target: tasbih?.target ?? 33,
                          ),
                          on,
                        ),
                      ),
                      if (tasbih != null) ...[
                        const Divider(height: 1),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
                          child: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final count in _tasbihCounts)
                                _ChoiceChip(
                                  label: arabicDigits(count),
                                  selected: tasbih.target == count,
                                  onTap: () => _replaceTask(
                                    context,
                                    tasbih.copyWith(target: count),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionHeader(
                    title: 'مهامي الخاصة',
                    action: TextButton.icon(
                      onPressed: () => _openCustomDialog(context),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('إضافة'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Card(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (customTasks.isEmpty)
                          Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              'لا مهام خاصة بعد',
                              style: theme.textTheme.bodyMedium?.copyWith(
                                color: colors.muted,
                              ),
                            ),
                          )
                        else
                          for (var i = 0; i < customTasks.length; i++) ...[
                            if (i > 0) const Divider(height: 1),
                            _CustomRow(
                              task: customTasks[i],
                              onEdit: () => _openCustomDialog(
                                context,
                                existing: customTasks[i],
                              ),
                              onDelete: () =>
                                  _setTask(context, customTasks[i], false),
                            ),
                          ],
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final String title;
  final String? subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return InkWell(
      onTap: () => onChanged(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title, style: theme.textTheme.titleSmall),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.muted,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Switch(value: value, onChanged: onChanged),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChoiceChip extends StatelessWidget {
  const _ChoiceChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Material(
        color: selected ? scheme.primary : scheme.surfaceContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.chip),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadii.chip),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            child: Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(
                color: selected ? scheme.onPrimary : scheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChipGroup extends StatelessWidget {
  const _ChipGroup({
    required this.title,
    required this.selected,
    required this.onToggle,
  });

  final String title;
  final Set<PrayerKind> selected;
  final void Function(PrayerKind prayer, bool on) onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final prayer in _prayers)
                _ChoiceChip(
                  label: prayer.arabicName,
                  selected: selected.contains(prayer),
                  onTap: () => onToggle(prayer, !selected.contains(prayer)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperRow extends StatelessWidget {
  const _StepperRow({required this.value, required this.onChanged});

  final int value;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = IconButton.styleFrom(minimumSize: const Size(48, 48));
    return Row(
      children: [
        IconButton(
          style: style,
          tooltip: 'إنقاص',
          icon: const Icon(Icons.remove_rounded),
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
        ),
        Expanded(
          child: Text(
            arabicDigits(value),
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
        IconButton(
          style: style,
          tooltip: 'زيادة',
          icon: const Icon(Icons.add_rounded),
          onPressed: value < 30 ? () => onChanged(value + 1) : null,
        ),
      ],
    );
  }
}

class _RemovableRow extends StatelessWidget {
  const _RemovableRow({required this.title, required this.onRemove});

  final String title;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
        child: Row(
          children: [
            Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            IconButton(
              style: IconButton.styleFrom(minimumSize: const Size(48, 48)),
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: onRemove,
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomRow extends StatelessWidget {
  const _CustomRow({
    required this.task,
    required this.onEdit,
    required this.onDelete,
  });

  final TaskDef task;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final style = IconButton.styleFrom(minimumSize: const Size(48, 48));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 52),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(start: 12, end: 4),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(task.title, style: theme.textTheme.titleSmall),
                  const SizedBox(height: 2),
                  Text(
                    _weekdaysSummary(task.weekdays),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.muted,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              style: style,
              tooltip: 'تعديل',
              icon: const Icon(Icons.edit_outlined),
              onPressed: onEdit,
            ),
            IconButton(
              style: style,
              tooltip: 'حذف',
              icon: const Icon(Icons.delete_outline),
              onPressed: onDelete,
            ),
          ],
        ),
      ),
    );
  }
}

class _AddRow extends StatelessWidget {
  const _AddRow({required this.title, required this.onTap});

  final String title;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: [
              Icon(Icons.add_rounded, size: 20, color: colors.accent),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            ],
          ),
        ),
      ),
    );
  }
}

class _CategoryPickerSheet extends StatefulWidget {
  const _CategoryPickerSheet({required this.categories});

  final List<AdhkarCategory> categories;

  @override
  State<_CategoryPickerSheet> createState() => _CategoryPickerSheetState();
}

class _CategoryPickerSheetState extends State<_CategoryPickerSheet> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = _query.trim();
    final filtered = [
      for (final c in widget.categories)
        if (query.isEmpty || c.title.contains(query)) c,
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Text(
              'أضف باباً من الأذكار',
              style: theme.textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _search,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'بحث',
                prefixIcon: Icon(Icons.search_rounded),
              ),
              onChanged: (value) => setState(() => _query = value),
            ),
          ),
          const Divider(height: 1),
          Flexible(
            child: filtered.isEmpty
                ? Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'لا أبواب مطابقة',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.of(context).muted,
                      ),
                    ),
                  )
                : ListView.builder(
                    shrinkWrap: true,
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final category = filtered[index];
                      return ListTile(
                        minTileHeight: 48,
                        title: Text(category.title),
                        subtitle: Text(arabicDigits(category.itemCount)),
                        trailing: const Icon(Icons.add_rounded),
                        onTap: () => Navigator.of(context).pop(category),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

typedef _CustomResult = ({String title, Set<int> weekdays});

class _CustomTaskDialog extends StatefulWidget {
  const _CustomTaskDialog({this.existing});

  final TaskDef? existing;

  @override
  State<_CustomTaskDialog> createState() => _CustomTaskDialogState();
}

class _CustomTaskDialogState extends State<_CustomTaskDialog> {
  late final TextEditingController _title;
  late Set<int> _selectedWeekdays;
  String? _error;

  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: widget.existing?.title ?? '');
    _selectedWeekdays = {...(widget.existing?.weekdays ?? kEveryDay)};
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  void _submit() {
    final title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'أدخل اسم المهمة');
      return;
    }
    if (_selectedWeekdays.isEmpty) {
      setState(() => _error = 'اختر يوماً واحداً على الأقل');
      return;
    }
    Navigator.of(
      context,
    ).pop<_CustomResult>((title: title, weekdays: {..._selectedWeekdays}));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return AlertDialog(
      title: Text(widget.existing == null ? 'إضافة مهمة' : 'تعديل المهمة'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              autofocus: widget.existing == null,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(labelText: 'اسم المهمة'),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 16),
            Text('الأيام', style: theme.textTheme.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (day, label) in _weekdays)
                  _ChoiceChip(
                    label: label,
                    selected: _selectedWeekdays.contains(day),
                    onTap: () => setState(() {
                      if (_selectedWeekdays.contains(day)) {
                        _selectedWeekdays.remove(day);
                      } else {
                        _selectedWeekdays.add(day);
                      }
                      _error = null;
                    }),
                  ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: theme.textTheme.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(onPressed: _submit, child: const Text('حفظ')),
      ],
    );
  }
}

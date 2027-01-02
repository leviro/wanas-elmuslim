import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import 'wird_form.dart';
import 'wird_format.dart';
import '../../widgets/async_states.dart';

class _WirdDetailData {
  const _WirdDetailData({
    required this.wird,
    required this.history,
    required this.todayDone,
  });

  final Wird wird;
  final List<WirdRecord> history;
  final int todayDone;
}

class WirdDetailScreen extends StatelessWidget {
  const WirdDetailScreen({super.key, required this.id});

  final int id;

  Future<_WirdDetailData?> _load(AppScope scope) async {
    final DateTime today = logicalDay(scope.user.prayerConfig, scope.clock());
    final Wird? wird = await scope.user.wird(id, today);
    if (wird == null) return null;
    final List<WirdRecord> history = await scope.user.wirdHistory(
      wird.id,
      wird.period,
      today,
      periods: 8,
    );
    final int todayDone = wird.period == WirdPeriod.day
        ? wird.done
        : (await scope.user.wirdHistory(
            wird.id,
            WirdPeriod.day,
            today,
            periods: 1,
          )).first.done;
    return _WirdDetailData(wird: wird, history: history, todayDone: todayDone);
  }

  Future<void> _showAmountDialog(
    BuildContext context,
    AppScope scope,
    Wird wird, {
    required bool isUndo,
    required int todayDone,
  }) async {
    final int? amount = await showDialog<int>(
      context: context,
      builder: (_) =>
          _AmountDialog(unit: wird.unit, isUndo: isUndo, todayDone: todayDone),
    );
    if (amount == null) return;
    await scope.user.addWirdProgress(
      wird.id,
      logicalDay(scope.user.prayerConfig, scope.clock()),
      isUndo ? -amount : amount,
    );
  }

  Future<void> _confirmDelete(
    BuildContext context,
    UserStore user,
    Wird wird,
  ) async {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('حذف الوِرد'),
        content: Text('هل تريد حذف «${wird.label}» وسجلّه؟'),
        actions: [
          TextButton(
            style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await user.deleteWird(wird.id);
    if (context.mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final Duration animDuration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 240);

    return ListenableBuilder(
      listenable: scope.user,
      builder: (BuildContext context, _) {
        return FutureBuilder<_WirdDetailData?>(
          future: _load(scope),
          builder:
              (BuildContext context, AsyncSnapshot<_WirdDetailData?> snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return Scaffold(
                    appBar: AppBar(title: const Text('الوِرد')),
                    body: const LoadingState(),
                  );
                }

                if (snapshot.hasError &&
                    snapshot.connectionState == ConnectionState.done) {
                  return Scaffold(
                    appBar: AppBar(title: const Text('الوِرد')),
                    body: const ErrorState(message: 'تعذّر تحميل الوِرد.'),
                  );
                }

                final _WirdDetailData? data = snapshot.data;

                if (data == null) {
                  return Scaffold(
                    appBar: AppBar(title: const Text('الوِرد')),
                    body: const EmptyState(message: 'الوِرد غير موجود.'),
                  );
                }
                final Wird wird = data.wird;
                return Scaffold(
                  appBar: AppBar(
                    title: Text(wird.label),
                    actions: [
                      IconButton(
                        tooltip: 'تعديل الوِرد',
                        icon: const Icon(Icons.edit_outlined),
                        onPressed: () => showWirdForm(context, existing: wird),
                      ),
                      IconButton(
                        tooltip: 'حذف الوِرد',
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () =>
                            _confirmDelete(context, scope.user, wird),
                      ),
                    ],
                  ),
                  body: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    children: [
                      _CurrentPeriodCard(
                        wird: wird,
                        animDuration: animDuration,
                      ),
                      const SizedBox(height: 12),
                      _ProgressActionsCard(
                        wird: wird,
                        todayDone: data.todayDone,
                        onAddOne: () => scope.user.addWirdProgress(
                          wird.id,
                          logicalDay(scope.user.prayerConfig, scope.clock()),
                          1,
                        ),
                        onAddCustom: () => _showAmountDialog(
                          context,
                          scope,
                          wird,
                          isUndo: false,
                          todayDone: data.todayDone,
                        ),
                        onUndo: data.todayDone > 0
                            ? () => _showAmountDialog(
                                context,
                                scope,
                                wird,
                                isUndo: true,
                                todayDone: data.todayDone,
                              )
                            : null,
                      ),
                      const SizedBox(height: 24),
                      _HistorySection(
                        wird: wird,
                        history: data.history,
                        animDuration: animDuration,
                      ),
                    ],
                  ),
                );
              },
        );
      },
    );
  }
}

class _CurrentPeriodCard extends StatelessWidget {
  const _CurrentPeriodCard({required this.wird, required this.animDuration});

  final Wird wird;
  final Duration animDuration;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);
    final int? target = wird.target;
    final bool hasTarget = target != null && target > 0;
    final bool reached = hasTarget && wird.done >= target;
    final double ratio = hasTarget ? (wird.done / target).clamp(0.0, 1.0) : 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(wird.period.currentName, style: text.titleMedium),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHigh,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    wird.period.arabicName,
                    style: text.labelMedium?.copyWith(color: extra.muted),
                  ),
                ),
                if (reached)
                  Icon(
                    Icons.check_circle_outline,
                    size: 20,
                    color: scheme.primary,
                    semanticLabel: 'تم بلوغ الهدف',
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              formatWirdProgress(wird),
              style: text.headlineSmall?.copyWith(
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
            if (hasTarget) ...[
              const SizedBox(height: 12),
              TweenAnimationBuilder<double>(
                tween: Tween<double>(end: ratio),
                duration: animDuration,
                curve: Curves.easeOutCubic,
                builder: (BuildContext context, double value, _) => ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: LinearProgressIndicator(
                    value: value,
                    minHeight: 10,
                    backgroundColor: scheme.surfaceContainerHigh,
                    color: scheme.primary,
                  ),
                ),
              ),
            ] else ...[
              const SizedBox(height: 4),
              Text(
                'بدون هدف محدد',
                style: text.bodyMedium?.copyWith(color: extra.muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProgressActionsCard extends StatelessWidget {
  const _ProgressActionsCard({
    required this.wird,
    required this.todayDone,
    required this.onAddOne,
    required this.onAddCustom,
    required this.onUndo,
  });

  final Wird wird;
  final int todayDone;
  final VoidCallback onAddOne;
  final VoidCallback onAddCustom;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);
    final String undoHint = wird.period == WirdPeriod.day
        ? 'التراجع ينقص من تسجيلات اليوم فقط.'
        : 'التراجع ينقص من تسجيلات اليوم فقط (${formatWirdCount(todayDone, wird.unit)} اليوم).';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onAddOne,
                  icon: const Icon(Icons.add_outlined),
                  label: Text(arabicDigits(1)),
                ),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onAddCustom,
                  icon: const Icon(Icons.add_circle_outline),
                  label: const Text('إضافة عدد'),
                ),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(48, 48),
                  ),
                  onPressed: onUndo,
                  icon: const Icon(Icons.undo_outlined),
                  label: const Text('تراجع'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(undoHint, style: text.bodySmall?.copyWith(color: extra.muted)),
          ],
        ),
      ),
    );
  }
}

class _HistorySection extends StatelessWidget {
  const _HistorySection({
    required this.wird,
    required this.history,
    required this.animDuration,
  });

  final Wird wird;
  final List<WirdRecord> history;
  final Duration animDuration;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);

    final int? target = wird.target;
    int maxValue = target ?? 0;
    for (final WirdRecord record in history) {
      if (record.done > maxValue) maxValue = record.done;
    }
    if (maxValue <= 0) maxValue = 1;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(formatWirdHistoryTitle(wird.period), style: text.titleMedium),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (int i = 0; i < history.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  _HistoryRow(
                    wird: wird,
                    record: history[i],
                    isCurrent: i == 0,
                    maxValue: maxValue,
                    animDuration: animDuration,
                    scheme: scheme,
                    text: text,
                    extra: extra,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.wird,
    required this.record,
    required this.isCurrent,
    required this.maxValue,
    required this.animDuration,
    required this.scheme,
    required this.text,
    required this.extra,
  });

  final Wird wird;
  final WirdRecord record;
  final bool isCurrent;
  final int maxValue;
  final Duration animDuration;
  final ColorScheme scheme;
  final TextTheme text;
  final AppColors extra;

  @override
  Widget build(BuildContext context) {
    final int? target = wird.target;
    final bool reached = target != null && target > 0 && record.done >= target;
    final double fraction = record.done <= 0
        ? 0.0
        : (record.done / maxValue).clamp(0.0, 1.0);
    final String range = formatWirdPeriodLabel(wird.period, record.start);
    final String dateLabel = isCurrent
        ? '${wird.period.currentName} · $range'
        : range;
    final String countLabel = formatWirdCount(record.done, wird.unit);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 8,
          runSpacing: 4,
          children: [
            Text(
              dateLabel,
              style: text.bodyMedium?.copyWith(
                color: isCurrent ? scheme.onSurface : extra.muted,
                fontWeight: isCurrent ? FontWeight.w600 : null,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  countLabel,
                  style: text.bodyMedium?.copyWith(
                    color: record.done > 0 ? scheme.onSurface : extra.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (reached) ...[
                  const SizedBox(width: 6),
                  Icon(
                    Icons.check_outlined,
                    size: 18,
                    color: scheme.primary,
                    semanticLabel: 'تم بلوغ الهدف',
                  ),
                ],
              ],
            ),
          ],
        ),
        const SizedBox(height: 6),
        TweenAnimationBuilder<double>(
          tween: Tween<double>(end: fraction),
          duration: animDuration,
          curve: Curves.easeOutCubic,
          builder: (BuildContext context, double value, _) => ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: value,
              minHeight: 8,
              backgroundColor: scheme.surfaceContainerHigh,
              color: scheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _AmountDialog extends StatefulWidget {
  const _AmountDialog({
    required this.unit,
    required this.isUndo,
    required this.todayDone,
  });

  final String unit;
  final bool isUndo;
  final int todayDone;

  @override
  State<_AmountDialog> createState() => _AmountDialogState();
}

class _AmountDialogState extends State<_AmountDialog> {
  late final TextEditingController _amount;
  String? _error;

  @override
  void initState() {
    super.initState();
    _amount = TextEditingController(text: widget.isUndo ? arabicDigits(1) : '');
  }

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  void _submit() {
    final int? parsed = parseWirdInt(_amount.text);
    if (parsed == null || parsed <= 0) {
      setState(() => _error = 'أدخل رقماً صحيحاً أكبر من صفر');
      return;
    }
    Navigator.of(context).pop(parsed);
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);
    final String fieldLabel = widget.unit.isEmpty
        ? 'العدد'
        : 'العدد (${widget.unit})';

    return AlertDialog(
      title: Text(widget.isUndo ? 'تراجع عن تسجيلات اليوم' : 'إضافة عدد'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (widget.isUndo) ...[
              Text(
                'ينقص هذا المقدار من تسجيلات اليوم فقط '
                '(${formatWirdCount(widget.todayDone, widget.unit)} اليوم).',
                style: text.bodyMedium?.copyWith(color: extra.muted),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _amount,
              autofocus: true,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: InputDecoration(
                labelText: fieldLabel,
                hintText: 'مثال: ٥',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _submit,
          child: Text(widget.isUndo ? 'تراجع' : 'إضافة'),
        ),
      ],
    );
  }
}

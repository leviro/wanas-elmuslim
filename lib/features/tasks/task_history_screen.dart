import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/checklist.dart';
import '../../data/companion.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/tasbih.dart';
import '../../data/tasks.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import '../../widgets/async_states.dart';

class _HistoryData {
  const _HistoryData({
    required this.days,
    required this.since,
    required this.doneByDay,
    required this.tasks,
    required this.wirds,
  });

  /// Oldest first, today last. Always 30 days.
  final List<DateTime> days;
  final DateTime since;
  final Map<String, Set<String>> doneByDay;
  final List<TaskDef> tasks;
  final List<Wird> wirds;
}

class TaskHistoryScreen extends StatefulWidget {
  const TaskHistoryScreen({super.key});

  @override
  State<TaskHistoryScreen> createState() => _TaskHistoryScreenState();
}

class _TaskHistoryScreenState extends State<TaskHistoryScreen> {
  AppScope? _scope;
  Future<_HistoryData>? _future;

  Future<_HistoryData> _load(AppScope scope) async {
    final user = scope.user;
    final today = logicalDay(user.prayerConfig, scope.clock());
    final days = [
      for (var offset = 29; offset >= 0; offset--)
        DateTime(today.year, today.month, today.day - offset),
    ];
    final tasks = user.tasks;
    final wirds = await user.wirds(today);
    final history = await user.checkHistory(days.first);
    // Days before the app was in use are not days missed.
    final launched = int.tryParse(user.setting('first_launch') ?? '');
    final started = [
      if (launched != null)
        logicalDay(
          user.prayerConfig,
          DateTime.fromMillisecondsSinceEpoch(launched),
        ),
      if (history.isNotEmpty)
        DateTime.parse(
          history.keys.reduce((a, b) => a.compareTo(b) < 0 ? a : b),
        ),
    ];
    final since = started.isEmpty
        ? today
        : started.reduce((a, b) => a.isBefore(b) ? a : b);
    final wantsQuran = tasks.any(
      (t) => t.kind == TaskKind.quran && t.target > 0,
    );
    final wantsTasbih = tasks.any(
      (t) => t.kind == TaskKind.tasbih && t.target > 0,
    );
    final doneByDay = <String, Set<String>>{};
    for (final day in days) {
      final key = formatLocalDay(day);
      final done = {...?history[key]};
      Map<String, int>? dhikrCounts;
      for (final task in tasks) {
        if (!task.weekdays.contains(day.weekday) || task.target <= 0) {
          continue;
        }
        switch (task.kind) {
          case TaskKind.quran when wantsQuran:
            if (await user.pagesReadOn(day) >= task.target) {
              done.add(task.id);
            }
          case TaskKind.tasbih when wantsTasbih:
            dhikrCounts ??= await user.dhikrCounts(day);
            if (tasbihTotal(dhikrCounts) >= task.target) {
              done.add(task.id);
            }
          default:
            break;
        }
      }
      if (wirds.isNotEmpty) {
        for (final wird in await user.wirds(day)) {
          final target = wird.target;
          if (target != null && wird.done >= target) {
            done.add('wird:${wird.id}');
          }
        }
      }
      doneByDay[key] = done;
    }
    return _HistoryData(
      since: since,
      days: days,
      doneByDay: doneByDay,
      tasks: tasks,
      wirds: wirds,
    );
  }

  void _reload() {
    final scope = _scope;
    if (scope == null) return;
    final future = _load(scope);
    setState(() {
      _future = future;
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    if (scope.user != _scope?.user) {
      _scope?.user.removeListener(_reload);
      scope.user.addListener(_reload);
    }
    _scope = scope;
    _future ??= _load(scope);
  }

  @override
  void dispose() {
    _scope?.user.removeListener(_reload);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final scheme = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('متابعة المهام')),
      body: FutureBuilder<_HistoryData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.hasError &&
              snapshot.connectionState == ConnectionState.done) {
            return const ErrorState(message: 'تعذّر تحميل المتابعة.');
          }

          final data = snapshot.data;

          if (data == null) {
            return const LoadingState();
          }

          final since = DateUtils.dateOnly(data.since);
          final user = AppScope.of(context).user;
          bool dueOn(TaskDef task, DateTime day) =>
              !day.isBefore(since) &&
              task.weekdays.contains(day.weekday) &&
              !(task.kind.ofPrayer && user.excused(day));

          ({int done, int due}) tally(Iterable<DateTime> days) {
            var done = 0;
            var due = 0;
            for (final day in days) {
              final dayDone = data.doneByDay[formatLocalDay(day)] ?? const {};
              for (final task in data.tasks) {
                if (!dueOn(task, day)) continue;
                due++;
                if (dayDone.contains(task.id)) done++;
              }
              for (final wird in data.wirds) {
                if (day.isBefore(since)) break;
                due++;
                if (dayDone.contains('wird:${wird.id}')) done++;
              }
              if (!day.isBefore(since)) {
                for (final item in kDailyChecklistItems) {
                  due++;
                  if (dayDone.contains(item.id)) done++;
                }
              }
            }
            return (done: done, due: due);
          }

          final today = tally([data.days.last]);
          final week = tally(data.days.sublist(data.days.length - 7));

          Widget square({required bool due, required bool done}) {
            final Color fill;
            final Color border;
            if (done) {
              fill = colors.accent;
              border = colors.accent;
            } else if (!due) {
              fill = scheme.surfaceContainerHighest.withValues(alpha: 0.35);
              border = scheme.outlineVariant.withValues(alpha: 0.5);
            } else {
              fill = Colors.transparent;
              border = colors.muted;
            }
            return Container(
              width: 14,
              height: 14,
              decoration: BoxDecoration(
                color: fill,
                border: Border.all(color: border),
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }

          Widget taskRow(TaskDef task) {
            final dueFlags = [for (final day in data.days) dueOn(task, day)];
            var done = 0;
            var due = 0;
            for (var i = 0; i < data.days.length; i++) {
              if (!dueFlags[i]) continue;
              due++;
              if ((data.doneByDay[formatLocalDay(data.days[i])] ?? const {})
                  .contains(task.id)) {
                done++;
              }
            }
            return Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            task.label,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${arabicDigits(done)} من ${arabicDigits(due)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 3,
                      runSpacing: 3,
                      children: [
                        for (var i = 0; i < data.days.length; i++)
                          square(
                            due: dueFlags[i],
                            done:
                                dueFlags[i] &&
                                (data.doneByDay[formatLocalDay(data.days[i])] ??
                                        const {})
                                    .contains(task.id),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          Widget wirdRow(Wird wird) {
            final id = 'wird:${wird.id}';
            var done = 0;
            for (final day in data.days) {
              if ((data.doneByDay[formatLocalDay(day)] ?? const {}).contains(
                id,
              )) {
                done++;
              }
            }
            return Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            wird.label,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${arabicDigits(done)} من ${arabicDigits(data.days.length)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 3,
                      runSpacing: 3,
                      children: [
                        for (final day in data.days)
                          square(
                            due: true,
                            done:
                                (data.doneByDay[formatLocalDay(day)] ??
                                        const {})
                                    .contains(id),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          Widget dailyRow(ChecklistItem item) {
            final dueFlags = [
              for (final day in data.days) !day.isBefore(since),
            ];
            var done = 0;
            var due = 0;
            for (var i = 0; i < data.days.length; i++) {
              if (!dueFlags[i]) continue;
              due++;
              if ((data.doneByDay[formatLocalDay(data.days[i])] ?? const {})
                  .contains(item.id)) {
                done++;
              }
            }
            return Card(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            style: theme.textTheme.titleSmall,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${arabicDigits(done)} من ${arabicDigits(due)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.muted,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 3,
                      runSpacing: 3,
                      children: [
                        for (var i = 0; i < data.days.length; i++)
                          square(
                            due: dueFlags[i],
                            done:
                                dueFlags[i] &&
                                (data.doneByDay[formatLocalDay(data.days[i])] ??
                                        const {})
                                    .contains(item.id),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Text(
                          'اليوم: ${arabicDigits(today.done)} من ${arabicDigits(today.due)}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.accent,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'آخر ${arabicDigits(7)} أيام: ${arabicDigits(week.done)} من ${arabicDigits(week.due)}',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: colors.accent,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              if (data.tasks.isEmpty && data.wirds.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'لا مهام لعرضها بعد',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: colors.muted,
                      ),
                    ),
                  ),
                )
              else ...[
                for (final task in data.tasks) ...[
                  taskRow(task),
                  const SizedBox(height: 8),
                ],
                for (final wird in data.wirds) ...[
                  wirdRow(wird),
                  const SizedBox(height: 8),
                ],
                for (final item in kDailyChecklistItems) ...[
                  dailyRow(item),
                  const SizedBox(height: 8),
                ],
              ],
            ],
          );
        },
      ),
    );
  }
}

/// Today's to-do list with a progress ring and a small flourish per tick.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/notification_router.dart';
import '../../core/dates.dart';
import '../../core/tick.dart';
import '../../data/checklist.dart';
import '../../data/companion.dart';
import '../../data/reminders/reminder_settings.dart';
import '../../data/tasks.dart';
import '../../theme/app_theme.dart';
import '../adhkar/adhkar_category_screen.dart';
import '../companion/follow_up_screen.dart';
import '../prayer/prayer_format.dart';
import '../tasks/task_history_screen.dart';
import '../tahara/tahara_screen.dart';
import '../tasks/task_setup_screen.dart';
import '../wird/wird_detail_screen.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';

class ChecklistCard extends StatefulWidget {
  const ChecklistCard({
    super.key,
    this.preview = 4,
    this.prayersElsewhere = false,
  });

  /// Rows shown before "show all".
  final int preview;

  /// Leaves prayers out of the short list, where the screen asks about them
  /// already. They still count, and show with the rest.
  final bool prayersElsewhere;

  @override
  State<ChecklistCard> createState() => _ChecklistCardState();
}

class _ChecklistCardState extends State<ChecklistCard> {
  AppScope? _scope;
  List<ChecklistItem> _items = const [];
  Set<String> _done = const {};

  /// Rows of the short list. They keep their place when ticked, so the tick
  /// is seen; a finished set is swapped for the next one a moment later.
  List<String> _preview = const [];
  bool _all = false;
  int _request = 0;
  Timer? _next;
  Timer? _tickTimer;
  DateTime? _lastDay;
  Set<String> _lastLocked = const {};
  int _streak = 0;
  int _mosque = 0;

  @override
  void initState() {
    super.initState();
    _tickTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _checkTime(),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    if (scope.user != _scope?.user) {
      _scope?.user.removeListener(_load);
      scope.user.addListener(_load);
    }
    _scope = scope;
    _load();
  }

  @override
  void dispose() {
    _next?.cancel();
    _tickTimer?.cancel();
    _scope?.user.removeListener(_load);
    super.dispose();
  }

  void _checkTime() {
    if (!mounted || _scope == null) return;
    final scope = _scope!;
    final now = scope.clock();
    final config = scope.user.prayerConfig;
    final today = logicalDay(config, now);
    if (_lastDay != null && _lastDay != today) {
      _load();
      return;
    }
    final prayerDay = prayerDayFor(config, today);
    final locked = {
      for (final item in _items)
        if (!isTaskAvailableForDay(item.id, prayerDay, now)) item.id,
    };
    if (locked.length != _lastLocked.length ||
        !locked.every(_lastLocked.contains)) {
      setState(() => _lastLocked = locked);
    }
  }

  Future<void> _load() async {
    final scope = _scope!;
    final request = ++_request;
    final now = scope.clock();
    final config = scope.user.prayerConfig;
    final today = logicalDay(config, now);
    final wirds = await scope.user.wirds(today);
    final items = dailyChecklist(
      tasks: scope.user.tasks,
      wirds: wirds,
      reminders: scope.user.reminders,
      day: today,
      excused: scope.user.excused(today),
      nawawi: await scope.user.dueNawawi(today),
      ayahRead: (await scope.user.checkedItems(
        today,
      )).contains(kDailyAyahCheck),
    );
    final done = await doneTasks(scope.user, items, wirds, today);
    final streak = obligationStreak(
      history: await scope.user.checkHistory(
        DateTime(today.year - 1, today.month, today.day),
      ),
      excused: scope.user.restsOn,
      today: today,
    );
    final mosque = await scope.user.mosquePrayers(
      DateTime(today.year, today.month, today.day - 6),
    );
    if (!mounted || request != _request) return;
    final prayerDay = prayerDayFor(config, today);
    setState(() {
      _lastDay = today;
      _lastLocked = {
        for (final item in items)
          if (!isTaskAvailableForDay(item.id, prayerDay, now)) item.id,
      };
      _streak = streak;
      _mosque = mosque;
      _items = items;
      _done = done;
      final ids = {for (final i in _items) i.id};
      _preview = _preview.where(ids.contains).take(widget.preview).toList();
      if (_preview.length < widget.preview) _preview = _firstOpen();
    });
  }

  /// Unfinished rows first, then finished ones to fill the space.
  List<String> _firstOpen() {
    final listed = _items.where(
      (i) => !widget.prayersElsewhere || i.task?.kind != TaskKind.prayer,
    );
    return [
      ...listed.where((i) => !_done.contains(i.id)),
      ...listed.where((i) => _done.contains(i.id)),
    ].take(widget.preview).map((i) => i.id).toList();
  }

  void _moveOn() {
    if (!mounted ||
        !_preview.every(_done.contains) ||
        _items.every((i) => _done.contains(i.id))) {
      return;
    }
    setState(() => _preview = _firstOpen());
  }

  Future<void> _toggle(ChecklistItem item) async {
    final scope = _scope!;
    final on = !_done.contains(item.id);
    final now = scope.clock();
    final today = logicalDay(scope.user.prayerConfig, now);
    final prayer = item.task?.prayer;

    if (!isTaskAvailable(item.id, scope.user.prayerConfig, today, now)) {
      return;
    }
    setState(
      () => _done = on ? {..._done, item.id} : ({..._done}..remove(item.id)),
    );
    if (on) await playTick();
    if (!await setTaskChecked(scope.user, item.id, today, on, now)) return;
    // A man who ticks a prayer is asked where he prayed it.
    if (on &&
        mounted &&
        item.task?.kind == TaskKind.prayer &&
        scope.user.gender == Gender.man) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => FollowUpScreen(prayer: prayer!, day: today),
        ),
      );
    }
    if (on && !_all && _preview.every(_done.contains)) {
      _next?.cancel();
      _next = Timer(const Duration(milliseconds: 900), _moveOn);
    }
  }

  Future<void> _openSetup() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const TaskSetupScreen()));
    await _load();
  }

  Future<void> _openHistory() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const TaskHistoryScreen()));
    await _load();
  }

  Future<void> _open(ChecklistItem item) async {
    final navigator = Navigator.of(context);
    if (item.wirdId case final id?) {
      await navigator.push(
        MaterialPageRoute<void>(builder: (_) => WirdDetailScreen(id: id)),
      );
    } else if (item.categoryId case final categoryId?) {
      final categories = await _scope!.adhkar.categories();
      final category = categories.where((c) => c.id == categoryId).firstOrNull;
      if (category == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => AdhkarCategoryScreen(category: category),
        ),
      );
    } else if (item.seed case final seed?) {
      final categories = await _scope!.adhkar.categories();
      final category = categories.where((c) => c.seed == seed).firstOrNull;
      if (category == null) return;
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => AdhkarCategoryScreen(category: category),
        ),
      );
    } else if (item.task case final task? when task.kind == TaskKind.prayer) {
      final today = logicalDay(_scope!.user.prayerConfig, _scope!.clock());
      await navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => FollowUpScreen(prayer: task.prayer!, day: today),
        ),
      );
      await _load();
    } else if (item.link case final link?) {
      await openLink(navigator, link);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 320);
    final done = _items.where((i) => _done.contains(i.id)).length;
    final complete = _items.isNotEmpty && done == _items.length;
    final scope = AppScope.of(context);
    final user = scope.user;
    final now = scope.clock();
    final today = logicalDay(user.prayerConfig, now);
    final prayerDay = prayerDayFor(user.prayerConfig, today);
    final excused = user.excused(today);
    final standing = [
      if (_streak > 0) '🔥 ${arabicDigits(_streak)} يوم على فرائضك',
      if (user.gender == Gender.man && _mosque > 0)
        '🕌 ${arabicDigits(_mosque)} في المسجد هذا الأسبوع',
    ].join('  ·  ');
    final shown = _all
        ? _items
        : [for (final id in _preview) ..._items.where((i) => i.id == id)];

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 4, 4),
        child: _ChecklistSize(
          duration: motion,
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  _ProgressRing(
                    value: _items.isEmpty ? 0 : done / _items.length,
                    complete: complete,
                    duration: motion,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('مهام اليوم', style: theme.textTheme.titleSmall),
                        AnimatedSwitcher(
                          duration: motion,
                          child: Text(
                            complete
                                ? _praise(_streak)
                                : '${arabicDigits(done)} من ${arabicDigits(_items.length)}',
                            key: ValueKey('$done/$complete'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: complete ? colors.accent : colors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    tooltip: 'تخصيص',
                    icon: const Icon(Icons.tune_rounded),
                    onPressed: _openSetup,
                  ),
                  IconButton(
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    tooltip: 'متابعة',
                    icon: const Icon(Icons.history_rounded),
                    onPressed: _openHistory,
                  ),
                ],
              ),
              if (!AppScope.of(context).user.tasksChosen) ...[
                const SizedBox(height: 4),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton.icon(
                    onPressed: _openSetup,
                    icon: const Icon(Icons.tune_rounded),
                    label: const Text('اختر مهام يومك'),
                  ),
                ),
              ],
              if (standing.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(standing, style: theme.textTheme.bodySmall),
                ),
              if (user.gender == null)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'لأتابع معك الصلاة، أنت:',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () => user.setGender(Gender.man),
                      child: const Text('رجل'),
                    ),
                    TextButton(
                      onPressed: () => user.setGender(Gender.woman),
                      child: const Text('امرأة'),
                    ),
                  ],
                ),
              if (user.gender == Gender.woman)
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        excused ? 'العذر مفعّل: لا أسئلة عن الصلاة' : '',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    TextButton(
                      onPressed: () async {
                        if (excused) {
                          await openTahara(context);
                        } else {
                          final scope = AppScope.of(context);
                          await user.setExcused(
                            true,
                            logicalDay(user.prayerConfig, scope.clock()),
                          );
                          await scope.notifications?.reschedule();
                        }
                      },
                      child: Text(excused ? 'طهرتُ' : 'عندي عذر'),
                    ),
                  ],
                ),
              const SizedBox(height: 2),
              for (final item in shown)
                _Row(
                  key: ValueKey(item.id),
                  item: item,
                  done: _done.contains(item.id),
                  available: isTaskAvailableForDay(item.id, prayerDay, now),
                  availableAt: taskAvailableAtForDay(item.id, prayerDay),
                  duration: motion,
                  onToggle: () => _toggle(item),
                  onOpen:
                      item.seed != null ||
                          item.wirdId != null ||
                          item.categoryId != null ||
                          item.link != null
                      ? () => _open(item)
                      : null,
                ),
              if (_items.length > widget.preview)
                TextButton(
                  onPressed: () => setState(() => _all = !_all),
                  child: Text(_all ? 'عرض أقل' : 'عرض الكل'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The line shown once everything is done, warmer at a milestone.
String _praise(int streak) => switch (streak) {
  3 ||
  7 ||
  30 ||
  100 ||
  365 => 'ما شاء الله، ${arabicDigits(streak)} أيام متتالية',
  _ => 'أتممت مهام اليوم، تقبّل الله',
};

class _ProgressRing extends StatelessWidget {
  const _ProgressRing({
    required this.value,
    required this.complete,
    required this.duration,
  });

  final double value;
  final bool complete;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return SizedBox.square(
      dimension: 34,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: value),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (context, v, _) => Stack(
          alignment: Alignment.center,
          children: [
            SizedBox.square(
              dimension: 34,
              child: CircularProgressIndicator(
                value: v,
                strokeWidth: 4,
                strokeCap: StrokeCap.round,
                color: colors.accent,
                backgroundColor: scheme.surfaceContainerHighest,
              ),
            ),
            AnimatedScale(
              scale: complete ? 1 : 0,
              duration: duration,
              curve: Curves.elasticOut,
              child: Icon(Icons.check_rounded, color: colors.accent),
            ),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    super.key,
    required this.item,
    required this.done,
    required this.available,
    required this.availableAt,
    required this.duration,
    required this.onToggle,
    required this.onOpen,
  });

  final ChecklistItem item;
  final bool done;
  final bool available;
  final DateTime? availableAt;
  final Duration duration;
  final VoidCallback onToggle;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final locked = !done && !available;
    final hint = locked && availableAt != null
        ? 'متاح عند ${formatPrayerTime(availableAt!)}'
        : null;
    return Row(
      children: [
        Semantics(
          checked: done,
          enabled: !locked,
          label: hint == null ? item.title : '${item.title}، $hint',
          button: true,
          excludeSemantics: true,
          onTap: locked ? null : onToggle,
          child: InkResponse(
            onTap: locked ? null : onToggle,
            radius: 24,
            child: SizedBox.square(
              dimension: 48,
              child: Center(
                child: AnimatedContainer(
                  duration: duration,
                  curve: Curves.easeOutBack,
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: done ? colors.accent : Colors.transparent,
                    border: Border.all(
                      color: done
                          ? colors.accent
                          : locked
                          ? theme.colorScheme.outlineVariant
                          : colors.muted,
                      width: 2,
                    ),
                  ),
                  child: locked
                      ? Icon(
                          Icons.lock_outline_rounded,
                          size: 13,
                          color: colors.muted,
                        )
                      : AnimatedScale(
                          scale: done ? 1 : 0,
                          duration: duration,
                          curve: Curves.elasticOut,
                          child: Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: theme.colorScheme.surface,
                          ),
                        ),
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: locked ? null : (onOpen ?? onToggle),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AnimatedDefaultTextStyle(
                    duration: duration,
                    style: theme.textTheme.bodyMedium!.copyWith(
                      color: done || locked
                          ? colors.muted
                          : theme.colorScheme.onSurface,
                      decoration: done
                          ? TextDecoration.lineThrough
                          : TextDecoration.none,
                      decorationColor: colors.muted,
                    ),
                    child: Text(item.title),
                  ),
                  if (hint != null)
                    Text(
                      hint,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.muted,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// At large text scales the checklist reflows substantially. Lay it out
// directly rather than animating its changing height.
class _ChecklistSize extends StatelessWidget {
  const _ChecklistSize({
    required this.duration,
    required this.curve,
    required this.alignment,
    required this.child,
  });

  final Duration duration;
  final Curve curve;
  final AlignmentGeometry alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (duration == Duration.zero ||
        MediaQuery.textScalerOf(context).scale(10) > 13) {
      return child;
    }
    return AnimatedSize(
      duration: duration,
      curve: curve,
      alignment: alignment,
      child: child,
    );
  }
}

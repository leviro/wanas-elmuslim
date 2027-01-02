/// Digital tasbih counter: a count per phrase and day, a clock or countdown,
/// and the totals of each month.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/device.dart';
import '../../core/dates.dart';
import '../../core/tick.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import '../adhkar/adhkar_ring.dart';
import '../wird/wird_format.dart';
import 'dhikr_hadiths_screen.dart';
import 'guided_session_screen.dart';
import 'pace.dart';
import 'tasbih_logic.dart';
import 'tasbih_templates.dart';
import '../../widgets/async_states.dart';

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key, this.phrase});

  /// Phrase to open on, in place of the last one used.
  final TasbihPhrase? phrase;

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  AppScope? _scope;
  Map<String, int> _counts = const {};
  late TasbihPhrase? _phrase = widget.phrase;
  TasbihTarget _target = TasbihTarget.t33;
  bool _loaded = false;
  int _request = 0;

  Timer? _clock;
  int _seconds = 0;

  /// Counts by itself while running.
  Timer? _auto;

  /// Length of the countdown. Zero counts up instead.
  int _minutes = 0;

  /// The set being counted, the step it is on and how far that step is.
  TasbihTemplate? _template;
  int _step = 0;
  int _done = 0;

  int get _count => _counts[_phrase?.id] ?? 0;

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

  bool get _buzzes => _scope?.user.setting(kTasbihVibrationSettingKey) != 'off';

  void _buzz(Future<void> Function() feel) {
    if (_buzzes) feel().ignore();
  }

  @override
  void dispose() {
    _stopAuto();
    _stopClock();
    _scope?.user.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final scope = _scope;
    if (scope == null) return;
    final request = ++_request;
    final counts = await scope.user.dhikrCounts(
      logicalDay(scope.user.prayerConfig, scope.clock()),
    );
    final target = TasbihTarget.parse(
      scope.user.setting(kTasbihTargetSettingKey),
    );
    if (!mounted || request != _request) return;
    setState(() {
      _counts = counts;
      _phrase ??=
          TasbihPhrase.values.asNameMap()[scope.user.setting(
            kTasbihPhraseSettingKey,
          )] ??
          TasbihPhrase.free;
      _target = target;
      _loaded = true;
    });
  }

  /// Counts one. True when that completed a round or the set.
  Future<bool> _tap() async {
    final scope = _scope;
    if (scope == null) return false;
    if (scope.user.setting(kTasbihSoundSettingKey) == 'off') {
      _buzz(HapticFeedback.lightImpact);
    } else {
      playTick(vibrate: _buzzes).ignore();
    }
    _startClock();
    final id = _phrase!.id;
    final next = await scope.user.tickDhikr(
      id,
      logicalDay(scope.user.prayerConfig, scope.clock()),
      kTasbihMaxTarget,
    );
    if (!mounted) return false;
    setState(() => _counts = {..._counts, id: next});
    if (_template != null) {
      _advance();
      return _template == null;
    }
    final limit = _target.count;
    if (limit != null && next % limit == 0) {
      _buzz(HapticFeedback.heavyImpact);
      return true;
    }
    return false;
  }

  Future<void> _startAuto() async {
    final pace = await choosePace(
      context,
      user: _scope!.user,
      phrase: _phrase!,
    );
    if (pace == null || !mounted) return;
    keepScreenOn(true);
    setState(() {
      _auto = Timer.periodic(
        Duration(milliseconds: (pace * 1000).round()),
        (_) => _autoTick(),
      );
    });
  }

  Future<void> _autoTick() async {
    // Left behind another screen or app, it stops counting.
    final state = WidgetsBinding.instance.lifecycleState;
    if ((state != null && state != AppLifecycleState.resumed) ||
        !(ModalRoute.of(context)?.isCurrent ?? true)) {
      setState(_stopAuto);
      return;
    }
    if (await _tap() && mounted) setState(_stopAuto);
  }

  void _stopAuto() {
    if (_auto == null) return;
    _auto!.cancel();
    _auto = null;
    keepScreenOn(false);
  }

  Future<void> _toggleVibration() async {
    await _scope!.user.setSetting(
      kTasbihVibrationSettingKey,
      _buzzes ? 'off' : 'on',
    );
    if (mounted) setState(() {});
  }

  /// Counts one towards the running step, moving on when it is complete.
  void _advance() {
    final template = _template!;
    final (_, count) = template.steps[_step];
    if (_done + 1 < count) {
      setState(() => _done++);
      return;
    }
    _buzz(HapticFeedback.heavyImpact);
    if (_step + 1 < template.steps.length) {
      setState(() {
        _step++;
        _done = 0;
        _phrase = template.steps[_step].$1;
      });
      return;
    }
    setState(_endTemplate);
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text('تمّ ورد ${template.name}')));
  }

  void _endTemplate() {
    _template = null;
    _step = 0;
    _done = 0;
  }

  Future<void> _chooseTemplate() async {
    final chosen = await showModalBottomSheet<TasbihTemplate>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (sheet) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: 16),
        children: [
          for (final template in kTasbihTemplates)
            ListTile(
              title: Text(template.name),
              subtitle: Text(
                [
                  for (final (phrase, count) in template.steps)
                    '${phrase.label} ${arabicDigits(count)}',
                ].join('، '),
              ),
              onTap: () => Navigator.of(sheet).pop(template),
            ),
        ],
      ),
    );
    if (chosen == null || !mounted) return;
    setState(() {
      _stopAuto();
      _template = chosen;
      _step = 0;
      _done = 0;
      _phrase = chosen.steps.first.$1;
    });
  }

  void _openGuided() {
    setState(_stopAuto);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => GuidedSessionScreen(phrase: _phrase!),
      ),
    );
  }

  Future<void> _toggleSound() async {
    final user = _scope!.user;
    final muted = user.setting(kTasbihSoundSettingKey) == 'off';
    await user.setSetting(kTasbihSoundSettingKey, muted ? 'on' : 'off');
    if (mounted) setState(() {});
  }

  void _startClock() {
    if (_clock != null) return;
    if (_minutes > 0) keepScreenOn(true);
    _clock = Timer.periodic(const Duration(seconds: 1), (_) => _second());
  }

  void _stopClock() {
    _clock?.cancel();
    _clock = null;
    if (_minutes > 0) keepScreenOn(false);
  }

  void _second() {
    // Time away from the app is not time spent counting.
    final state = WidgetsBinding.instance.lifecycleState;
    if (state != null && state != AppLifecycleState.resumed) return;
    if (_minutes == 0 || _seconds + 1 < _minutes * 60) {
      setState(() => _seconds++);
      return;
    }
    final minutes = _minutes;
    _stopClock();
    setState(() => _seconds = 0);
    _buzz(HapticFeedback.vibrate);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('انتهى المؤقت: ${arabicDigits(minutes)} دقائق')),
    );
  }

  /// A countdown starts when chosen. The clock waits for the first tap.
  void _setTimer(int minutes) {
    _stopClock();
    setState(() {
      _minutes = minutes;
      _seconds = 0;
    });
    if (minutes > 0) _startClock();
  }

  Future<void> _selectPhrase(TasbihPhrase phrase) async {
    final scope = _scope;
    if (scope == null || (phrase == _phrase && _template == null)) return;
    setState(() {
      _stopAuto();
      _endTemplate();
      _phrase = phrase;
    });
    await scope.user.setSetting(kTasbihPhraseSettingKey, phrase.name);
  }

  void _showHistory() {
    final user = _scope!.user;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _MonthlyTotals(user: user),
    );
  }

  Future<void> _selectTarget(TasbihTarget target) async {
    final scope = _scope;
    if (scope == null || target == _target) return;
    setState(() => _target = target);
    await scope.user.setSetting(kTasbihTargetSettingKey, target.storageValue);
  }

  Future<void> _confirmReset() async {
    final scope = _scope;
    if (scope == null) return;
    final phrase = _phrase!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('تصفير السبحة'),
        content: Text(
          'يُصفَّر عدّاد اليوم لـ«${phrase.label}» ويُحذف من سجل الشهر.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('إلغاء'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('تصفير'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await scope.user.resetDhikr(
      phrase.id,
      logicalDay(scope.user.prayerConfig, scope.clock()),
    );
    if (!mounted) return;
    _stopClock();
    setState(() {
      _stopAuto();
      _counts = {..._counts}..remove(phrase.id);
      _seconds = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final step = _template?.steps[_step];
    final limit = step == null ? _target.count : step.$2;
    final snapshot = step == null
        ? computeTasbihSnapshot(todayTotal: _count, target: _target)
        : TasbihSnapshot(
            todayTotal: _count,
            displayCount: _done,
            rounds: 0,
            ringProgress: _done / step.$2,
            justCompletedRound: false,
          );
    final muted = _scope?.user.setting(kTasbihSoundSettingKey) == 'off';
    Widget tapArea() => Stack(
      fit: StackFit.expand,
      children: [
        _TasbihTapArea(snapshot: snapshot, limit: limit, onTap: _tap),
        PositionedDirectional(
          top: 8,
          end: 8,
          child: Column(
            children: [
              IconButton(
                tooltip: muted ? 'تشغيل صوت العدّ' : 'كتم صوت العدّ',
                icon: Icon(
                  muted ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                  color: AppColors.of(context).muted,
                ),
                onPressed: _toggleSound,
              ),
              IconButton(
                tooltip: _buzzes ? 'إيقاف الهزاز' : 'تشغيل الهزاز',
                icon: Icon(
                  _buzzes ? Icons.vibration_rounded : Icons.mobile_off_rounded,
                  color: AppColors.of(context).muted,
                ),
                onPressed: _toggleVibration,
              ),
            ],
          ),
        ),
        PositionedDirectional(
          top: 8,
          start: 8,
          child: _auto == null
              ? IconButton(
                  tooltip: 'العدّ بالوقت',
                  icon: Icon(
                    Icons.av_timer_rounded,
                    color: AppColors.of(context).muted,
                  ),
                  onPressed: _startAuto,
                )
              : IconButton.filled(
                  tooltip: 'إيقاف العدّ بالوقت',
                  icon: const Icon(Icons.stop_rounded),
                  onPressed: () => setState(_stopAuto),
                ),
        ),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('السبحة'),
        actions: [
          IconButton(
            tooltip: 'سجل الشهور',
            icon: const Icon(Icons.bar_chart_rounded),
            onPressed: _loaded ? _showHistory : null,
          ),
          Semantics(
            button: true,
            label: 'تصفير السبحة',
            child: IconButton(
              tooltip: 'تصفير السبحة',
              icon: const Icon(Icons.restart_alt_rounded),
              onPressed: _count > 0 ? _confirmReset : null,
            ),
          ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Short screens, and large text, scroll instead of squeezing.
                  final compactHeight =
                      constraints.maxHeight < 560 ||
                      MediaQuery.textScalerOf(context).scale(10) > 12;
                  final content = Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _PhraseSelector(
                          selected: _phrase!,
                          onSelected: _selectPhrase,
                          onTemplates: _chooseTemplate,
                          onGuided: _openGuided,
                        ),
                        const SizedBox(height: 8),
                        if (_template case final template?)
                          Card(
                            child: ListTile(
                              dense: true,
                              title: Text(template.name),
                              subtitle: Text(
                                'الخطوة ${arabicDigits(_step + 1)} من '
                                '${arabicDigits(template.steps.length)}',
                              ),
                              trailing: TextButton(
                                onPressed: () => setState(_endTemplate),
                                child: const Text('إنهاء'),
                              ),
                            ),
                          )
                        else
                          _TargetSelector(
                            selected: _target,
                            onSelected: _selectTarget,
                          ),
                        const SizedBox(height: 12),
                        if (compactHeight)
                          SizedBox(height: 220, child: tapArea())
                        else
                          Expanded(child: tapArea()),
                        const SizedBox(height: 12),
                        _TasbihStatsRow(
                          rounds: limit == null || step != null
                              ? '—'
                              : arabicDigits(snapshot.rounds),
                          allToday: tasbihTotal(_counts),
                          seconds: _seconds,
                          minutes: _minutes,
                          onTimer: _setTimer,
                        ),
                        const SizedBox(height: 8),
                        Card(
                          child: ListTile(
                            dense: true,
                            leading: Icon(
                              Icons.auto_stories_rounded,
                              color: AppColors.of(context).accent,
                            ),
                            title: const Text('فضل الذكر'),
                            subtitle: const Text('من صحيحَي البخاري ومسلم'),
                            trailing: const Icon(Icons.chevron_right_rounded),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const DhikrHadithsScreen(),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                  if (compactHeight) {
                    return SingleChildScrollView(child: content);
                  }
                  return content;
                },
              ),
            ),
    );
  }
}

class _PhraseSelector extends StatefulWidget {
  const _PhraseSelector({
    required this.selected,
    required this.onSelected,
    required this.onTemplates,
    required this.onGuided,
  });

  final TasbihPhrase selected;
  final ValueChanged<TasbihPhrase> onSelected;
  final VoidCallback onTemplates;
  final VoidCallback onGuided;

  @override
  State<_PhraseSelector> createState() => _PhraseSelectorState();
}

class _PhraseSelectorState extends State<_PhraseSelector> {
  final _selectedKey = GlobalKey();

  /// A phrase opened from elsewhere may sit past the edge of the row.
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final chip = _selectedKey.currentContext;
      if (chip != null) Scrollable.ensureVisible(chip, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ActionChip(
            avatar: const Icon(Icons.playlist_play_rounded, size: 18),
            label: const Text('أوراد'),
            onPressed: widget.onTemplates,
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: ActionChip(
            avatar: const Icon(Icons.record_voice_over_outlined, size: 18),
            label: const Text('اذكر معي'),
            onPressed: widget.onGuided,
          ),
        ),
        for (final phrase in TasbihPhrase.values)
          Padding(
            key: phrase == widget.selected ? _selectedKey : null,
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: ChoiceChip(
              label: Text(phrase.label),
              selected: phrase == widget.selected,
              onSelected: (_) => widget.onSelected(phrase),
            ),
          ),
      ],
    ),
  );
}

class _TargetSelector extends StatelessWidget {
  const _TargetSelector({required this.selected, required this.onSelected});

  final TasbihTarget selected;
  final ValueChanged<TasbihTarget> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 180);

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        borderRadius: BorderRadius.circular(AppRadii.tile),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Row(
        children: [
          for (final choice in TasbihTarget.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: choice == selected,
                label: 'الهدف ${choice.label}',
                child: Material(
                  color: Colors.transparent,
                  borderRadius: BorderRadius.circular(AppRadii.chip),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => onSelected(choice),
                    child: AnimatedContainer(
                      duration: duration,
                      curve: Curves.easeOutCubic,
                      constraints: const BoxConstraints(minHeight: 48),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: choice == selected
                            ? scheme.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(AppRadii.chip),
                      ),
                      child: Center(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            choice.label,
                            maxLines: 1,
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: choice == selected
                                  ? scheme.onPrimary
                                  : scheme.onSurface,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TasbihTapArea extends StatelessWidget {
  const _TasbihTapArea({
    required this.snapshot,
    required this.limit,
    required this.onTap,
  });

  final TasbihSnapshot snapshot;

  /// What is being counted up to, or null for open counting.
  final int? limit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final limit = this.limit;
    final subLabel = limit == null ? 'عدّ مفتوح' : 'من ${arabicDigits(limit)}';

    return TactilePress(
      pressedScale: 0.985,
      child: Semantics(
        button: true,
        label:
            'زر التسبيح، العدد ${arabicDigits(snapshot.displayCount)}${limit != null ? ' من ${arabicDigits(limit)}' : ''}',
        child: Card(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.hero),
            side: BorderSide(
              color: snapshot.justCompletedRound
                  ? extra.accent.withValues(alpha: 0.6)
                  : scheme.outlineVariant,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final textScale =
                    MediaQuery.textScalerOf(context).scale(14) / 14;
                final promptReserve = 12.0 + (22.0 * textScale);
                const pad = 28.0;
                final showPrompt =
                    constraints.maxHeight >= 130.0 + pad + promptReserve;
                final maxRingHeight =
                    constraints.maxHeight -
                    pad -
                    (showPrompt ? promptReserve : 0.0);
                final maxRingWidth = constraints.maxWidth - pad;
                final ringSize = math
                    .min(maxRingWidth, maxRingHeight)
                    .clamp(96.0, 236.0);

                return Padding(
                  padding: const EdgeInsets.all(14),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AdhkarProgressRing(
                            value: snapshot.ringProgress,
                            size: ringSize,
                            strokeWidth: ringSize >= 170 ? 10 : 8,
                            progressColor: snapshot.justCompletedRound
                                ? extra.accent
                                : scheme.primary,
                            trackColor: scheme.surfaceContainerHighest,
                            fillColor: snapshot.justCompletedRound
                                ? scheme.secondaryContainer.withValues(
                                    alpha: 0.4,
                                  )
                                : scheme.surface,
                            child: Padding(
                              padding: const EdgeInsets.all(20),
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // Arabic zero is a lone dot, which reads
                                    // as a fault at this size.
                                    if (snapshot.displayCount == 0)
                                      Icon(
                                        Icons.touch_app_rounded,
                                        size: 56,
                                        color: extra.accent,
                                        semanticLabel: arabicDigits(0),
                                      )
                                    else
                                      Text(
                                        arabicDigits(snapshot.displayCount),
                                        style: theme.textTheme.displayLarge
                                            ?.copyWith(
                                              fontSize: 72,
                                              color: snapshot.justCompletedRound
                                                  ? extra.accent
                                                  : scheme.onSurface,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                      ),
                                    const SizedBox(height: 2),
                                    Text(
                                      subLabel,
                                      style: theme.textTheme.labelMedium
                                          ?.copyWith(color: extra.muted),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (showPrompt) ...[
                            const SizedBox(height: 10),
                            Text(
                              'اضغط في أي مكان للعدّ',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: extra.muted,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TasbihStatsRow extends StatelessWidget {
  const _TasbihStatsRow({
    required this.rounds,
    required this.allToday,
    required this.seconds,
    required this.minutes,
    required this.onTimer,
  });

  final String rounds;
  final int allToday;
  final int seconds;
  final int minutes;
  final ValueChanged<int> onTimer;

  String get _time {
    final left = minutes == 0 ? seconds : minutes * 60 - seconds;
    final text =
        '${'${left ~/ 60}'.padLeft(2, '0')}:${'${left % 60}'.padLeft(2, '0')}';
    return arabicDigits(text);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);

    Widget statTile(String label, String value, {bool menu = false}) => Card(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    label,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: extra.muted,
                    ),
                  ),
                ),
                if (menu)
                  Icon(Icons.expand_more_rounded, size: 16, color: extra.muted),
              ],
            ),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: AlignmentDirectional.centerStart,
              child: Text(
                value,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: statTile('الدورات', rounds)),
          const SizedBox(width: 8),
          Expanded(child: statTile('إجمالي اليوم', arabicDigits(allToday))),
          const SizedBox(width: 8),
          Expanded(
            child: PopupMenuButton<int>(
              tooltip: 'المؤقت',
              onSelected: onTimer,
              itemBuilder: (_) => [
                const PopupMenuItem(value: 0, child: Text('عدّاد وقت')),
                for (final m in const [5, 10, 15, 30])
                  PopupMenuItem(
                    value: m,
                    child: Text('مؤقت ${arabicDigits(m)} دقيقة'),
                  ),
              ],
              child: statTile(
                minutes == 0 ? 'الوقت' : 'المتبقي',
                _time,
                menu: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What was counted in each month, by phrase.
class _MonthlyTotals extends StatelessWidget {
  const _MonthlyTotals({required this.user});

  final UserStore user;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder(
      future: user.dhikrByMonth([for (final p in TasbihPhrase.values) p.id]),
      builder: (context, snapshot) {
        if (snapshot.hasError &&
            snapshot.connectionState == ConnectionState.done) {
          return const SizedBox(
            height: 160,
            child: ErrorState(message: 'تعذّر تحميل سجل التسبيح.'),
          );
        }

        final rows = snapshot.data;

        if (rows == null) {
          return const SizedBox(height: 160, child: LoadingState());
        }
        final months = <String, Map<String, int>>{};
        for (final row in rows) {
          (months[row.month] ??= {})[row.id] = row.count;
        }
        return ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
          children: [
            if (months.isEmpty)
              const Padding(
                padding: EdgeInsets.all(24),
                child: EmptyState(message: 'لا تسبيح مسجل بعد.'),
              ),
            for (final MapEntry(key: month, value: counts)
                in months.entries) ...[
              Padding(
                padding: const EdgeInsets.only(top: 8, bottom: 4),
                child: Text(
                  '${formatWirdPeriodLabel(WirdPeriod.month, DateTime.parse('$month-01'))}: '
                  '${arabicDigits(tasbihTotal(counts))}',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              for (final phrase in TasbihPhrase.values)
                if (counts[phrase.id] case final count?)
                  Row(
                    children: [
                      Expanded(child: Text(phrase.label)),
                      Text(arabicDigits(count)),
                    ],
                  ),
            ],
          ],
        );
      },
    );
  }
}

/// Digital tasbih counter backed by `UserStore.tickDhikr('tasbih', ...)`.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/tick.dart';
import '../../theme/app_theme.dart';
import '../adhkar/adhkar_ring.dart';
import 'tasbih_logic.dart';

class TasbihScreen extends StatefulWidget {
  const TasbihScreen({super.key});

  @override
  State<TasbihScreen> createState() => _TasbihScreenState();
}

class _TasbihScreenState extends State<TasbihScreen> {
  AppScope? _scope;
  int _todayTotal = 0;
  TasbihTarget _target = TasbihTarget.t33;
  bool _loaded = false;
  int _request = 0;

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
    _scope?.user.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final scope = _scope;
    if (scope == null) return;
    final request = ++_request;
    final counts = await scope.user.dhikrCounts(scope.clock());
    final target = TasbihTarget.parse(
      scope.user.setting(kTasbihTargetSettingKey),
    );
    if (!mounted || request != _request) return;
    setState(() {
      _todayTotal = counts[kTasbihDhikrId] ?? 0;
      _target = target;
      _loaded = true;
    });
  }

  Future<void> _tap() async {
    final scope = _scope;
    if (scope == null) return;
    playTick().ignore();
    final nextTotal = await scope.user.tickDhikr(
      kTasbihDhikrId,
      scope.clock(),
      kTasbihMaxTarget,
    );
    if (!mounted) return;
    final limit = _target.count;
    final completedRound =
        limit != null && nextTotal > 0 && nextTotal % limit == 0;
    setState(() => _todayTotal = nextTotal);
    if (completedRound) {
      HapticFeedback.heavyImpact().ignore();
    }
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('تصفير السبحة'),
        content: const Text('هل تريد تصفير عدّاد اليوم؟'),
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
    await scope.user.resetDhikr(kTasbihDhikrId, scope.clock());
    if (!mounted) return;
    setState(() => _todayTotal = 0);
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = computeTasbihSnapshot(
      todayTotal: _todayTotal,
      target: _target,
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('السبحة'),
        actions: [
          Semantics(
            button: true,
            label: 'تصفير السبحة',
            child: IconButton(
              tooltip: 'تصفير السبحة',
              icon: const Icon(Icons.restart_alt_rounded),
              onPressed: _todayTotal > 0 ? _confirmReset : null,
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
                  final compactHeight = constraints.maxHeight < 420;
                  final content = Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _TargetSelector(
                          selected: _target,
                          onSelected: _selectTarget,
                        ),
                        const SizedBox(height: 12),
                        if (compactHeight)
                          SizedBox(
                            height: 220,
                            child: _TasbihTapArea(
                              snapshot: snapshot,
                              target: _target,
                              onTap: _tap,
                            ),
                          )
                        else
                          Expanded(
                            child: _TasbihTapArea(
                              snapshot: snapshot,
                              target: _target,
                              onTap: _tap,
                            ),
                          ),
                        const SizedBox(height: 12),
                        _TasbihStatsRow(snapshot: snapshot, target: _target),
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
    required this.target,
    required this.onTap,
  });

  final TasbihSnapshot snapshot;
  final TasbihTarget target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final limit = target.count;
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
  const _TasbihStatsRow({required this.snapshot, required this.target});

  final TasbihSnapshot snapshot;
  final TasbihTarget target;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);

    Widget statTile(String label, String value) => Card(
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
            Text(
              label,
              style: theme.textTheme.labelMedium?.copyWith(color: extra.muted),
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
          Expanded(
            child: statTile(
              'الدورات',
              target.count == null ? '—' : arabicDigits(snapshot.rounds),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: statTile('إجمالي اليوم', arabicDigits(snapshot.todayTotal)),
          ),
        ],
      ),
    );
  }
}

/// Focus-mode and list-mode adhkar reader with animated counter ring,
/// resume at first unfinished dhikr, checklist completion marking, and
/// light completion state.
library;

import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/report_dialog.dart';
import '../../core/dates.dart';
import '../../core/tick.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/checklist.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../theme/app_theme.dart';
import 'adhkar_logic.dart';
import 'adhkar_order_screen.dart';
import 'adhkar_ring.dart';
import 'dhikr_text.dart';

class AdhkarCategoryScreen extends StatefulWidget {
  const AdhkarCategoryScreen({
    super.key,
    required this.category,
    this.initialItemId,
    this.markDailyDhikr = false,
  });

  final AdhkarCategory category;

  /// Optional dhikr id to open directly (e.g. from favourites).
  final String? initialItemId;

  /// When true, completing [initialItemId]'s counter marks [kDailyDhikrCheck]
  /// done for today.
  final bool markDailyDhikr;

  @override
  State<AdhkarCategoryScreen> createState() => _AdhkarCategoryScreenState();
}

class _AdhkarCategoryScreenState extends State<AdhkarCategoryScreen> {
  PageController? _controller;
  AppScope? _scope;
  Timer? _advanceTimer;

  List<DhikrItem> _items = const [];

  /// The items as they come, before the user's own order.
  List<DhikrItem> _defaults = const [];
  Map<String, int> _counts = const {};
  Set<String> _favourites = const {};
  int _index = 0;
  bool _loaded = false;
  bool _listMode = false;
  bool _showCompletion = false;
  bool _markedChecklist = false;
  Object? _error;
  int _request = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    final userChanged = _scope != null && scope.user != _scope!.user;
    if (scope.user != _scope?.user) {
      _scope?.user.removeListener(_reloadUserState);
      scope.user.addListener(_reloadUserState);
    }
    _scope = scope;
    if (!_loaded || userChanged) {
      _initialLoad();
    } else {
      _reloadUserState();
    }
  }

  @override
  void didUpdateWidget(AdhkarCategoryScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.category.id != widget.category.id ||
        oldWidget.initialItemId != widget.initialItemId) {
      _advanceTimer?.cancel();
      _initialLoad();
    }
  }

  @override
  void dispose() {
    _advanceTimer?.cancel();
    _scope?.user.removeListener(_reloadUserState);
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _initialLoad() async {
    final scope = _scope;
    if (scope == null) return;
    final request = ++_request;
    try {
      final defaults = await scope.adhkar.items(widget.category.id);
      final items = savedOrder(scope.user, widget.category.id, defaults);
      final counts = await scope.user.dhikrCounts(
        logicalDay(scope.user.prayerConfig, scope.clock()),
      );
      final favourites = await scope.user.favoriteDhikr();
      if (!mounted || request != _request) return;
      final startIndex = initialReaderIndex(
        items,
        counts,
        initialItemId: widget.initialItemId,
      );
      final progress = computeSetProgress(items, counts);
      _controller?.dispose();
      _controller = PageController(initialPage: startIndex);
      setState(() {
        _defaults = defaults;
        _items = items;
        _counts = Map<String, int>.of(counts);
        _favourites = Set<String>.of(favourites);
        _index = startIndex;
        _showCompletion = widget.initialItemId == null && progress.isComplete;
        _loaded = true;
        _error = null;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _error = error;
        _loaded = true;
      });
    }
  }

  Future<void> _reloadUserState() async {
    final scope = _scope;
    if (scope == null || !_loaded) return;
    final request = ++_request;
    final counts = await scope.user.dhikrCounts(
      logicalDay(scope.user.prayerConfig, scope.clock()),
    );
    final favourites = await scope.user.favoriteDhikr();
    if (!mounted || request != _request) return;
    final current = _items.isEmpty
        ? null
        : _items[_index.clamp(0, _items.length - 1)].id;
    final items = savedOrder(scope.user, widget.category.id, _defaults);
    final moved = current == null
        ? _index
        : items.indexWhere((item) => item.id == current);
    setState(() {
      _counts = Map<String, int>.of(counts);
      _favourites = Set<String>.of(favourites);
      _items = items;
      if (moved != _index && moved >= 0) {
        // The same dhikr stays on screen after the order changes.
        _index = moved;
        if (!_listMode) {
          _controller?.dispose();
          _controller = PageController(initialPage: moved);
        }
      }
    });
  }

  Future<void> _tickItem(DhikrItem item, {int? focusPage}) async {
    final scope = _scope;
    if (scope == null) return;
    final disableAnimations = MediaQuery.disableAnimationsOf(context);
    final now = scope.clock();
    final today = logicalDay(scope.user.prayerConfig, now);
    final target = item.count <= 0 ? 1 : item.count;
    final previousCount = _counts[item.id] ?? 0;

    playTick().ignore();
    final newCount = await scope.user.tickDhikr(item.id, today, target);
    if (!mounted) return;

    final updatedCounts = Map<String, int>.of(_counts)..[item.id] = newCount;
    setState(() => _counts = updatedCounts);

    final reachedNow = previousCount < target && newCount >= target;
    if (!reachedNow) return;

    HapticFeedback.heavyImpact().ignore();

    if (widget.markDailyDhikr && item.id == widget.initialItemId) {
      await scope.user.setChecked(kDailyDhikrCheck, today, true);
      if (!mounted) return;
    }

    final progress = computeSetProgress(_items, updatedCounts);
    if (progress.isComplete) {
      final period = currentPeriod(scope.user.prayerConfig, now);
      final checklistId = checklistIdForCompletedSeed(
        widget.category.seed,
        now: now,
        period: period,
      );
      if (checklistId != null &&
          await setTaskChecked(scope.user, checklistId, today, true, now)) {
        if (mounted) setState(() => _markedChecklist = true);
      }
      // A task the user added for this very section.
      await scope.user.setChecked(
        'adhkar:cat:${widget.category.id}',
        today,
        true,
      );
      if (!mounted) return;
      if (focusPage != null) {
        _advanceTimer?.cancel();
        _advanceTimer = Timer(const Duration(milliseconds: 350), () {
          if (!mounted) return;
          setState(() => _showCompletion = true);
        });
      }
      return;
    }

    if (focusPage == null) return;
    final nextPage = focusPage + 1 < _items.length
        ? focusPage + 1
        : firstUnfinishedIndex(_items, updatedCounts);
    if (nextPage == focusPage) return;

    _advanceTimer?.cancel();
    _advanceTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _goToPage(nextPage, disableAnimations: disableAnimations);
    });
  }

  void _goToPage(int page, {required bool disableAnimations}) {
    final controller = _controller;
    if (controller == null || !controller.hasClients) {
      setState(() => _index = page);
      return;
    }
    if (disableAnimations) {
      controller.jumpToPage(page);
    } else {
      controller.animateToPage(
        page,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _resetSingle(DhikrItem item) async {
    final scope = _scope;
    if (scope == null) return;
    _advanceTimer?.cancel();
    await scope.user.resetDhikr(
      item.id,
      logicalDay(scope.user.prayerConfig, scope.clock()),
    );
    if (!mounted) return;
    setState(() {
      _counts = Map<String, int>.of(_counts)..remove(item.id);
    });
  }

  Future<void> _restartCategory() async {
    final scope = _scope;
    if (scope == null) return;
    _advanceTimer?.cancel();
    final today = logicalDay(scope.user.prayerConfig, scope.clock());
    for (final item in _items) {
      await scope.user.resetDhikr(item.id, today);
    }
    if (!mounted) return;
    final cleared = Map<String, int>.of(_counts);
    for (final item in _items) {
      cleared.remove(item.id);
    }
    _controller?.dispose();
    _controller = PageController(initialPage: 0);
    setState(() {
      _counts = cleared;
      _index = 0;
      _showCompletion = false;
      _markedChecklist = false;
    });
  }

  Future<void> _showFontSizeSheet() async {
    final scope = _scope;
    if (scope == null) return;
    await showModalBottomSheet<void>(
      context: context,
      builder: (_) => _FontSizeSheet(
        initialSize: scope.user.readingFontSize,
        onCommit: (size) => scope.user.setReadingFontSize(size),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.category.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        actions: [
          if (_loaded && _items.length > 1)
            IconButton(
              tooltip: 'ترتيب الأذكار',
              icon: const Icon(Icons.swap_vert_rounded),
              onPressed: () {
                _advanceTimer?.cancel();
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => AdhkarOrderScreen(
                      category: widget.category,
                      defaults: _defaults,
                    ),
                  ),
                );
              },
            ),
          if (_loaded && _items.isNotEmpty)
            Semantics(
              button: true,
              label: _listMode ? 'وضع التركيز' : 'عرض القائمة',
              child: IconButton(
                tooltip: _listMode ? 'وضع التركيز' : 'عرض القائمة',
                icon: Icon(
                  _listMode
                      ? Icons.crop_portrait_rounded
                      : Icons.view_list_rounded,
                ),
                onPressed: () {
                  _advanceTimer?.cancel();
                  setState(() {
                    _listMode = !_listMode;
                    if (!_listMode) {
                      _controller?.dispose();
                      _controller = PageController(
                        initialPage: _index.clamp(0, _items.length - 1),
                      );
                    }
                  });
                },
              ),
            ),
        ],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? const Center(child: Text('تعذّر تحميل الأذكار.'))
          : _items.isEmpty
          ? const Center(child: Text('لا أذكار هنا.'))
          : _listMode
          ? _buildListMode(context, scope)
          : _showCompletion
          ? _buildCompletionState(context)
          : _buildFocusMode(context, scope),
    );
  }

  Widget _buildFocusMode(BuildContext context, AppScope scope) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final disableAnimations = MediaQuery.disableAnimationsOf(context);

    final index = _index.clamp(0, _items.length - 1);
    final current = _items[index];
    final currentTarget = current.count <= 0 ? 1 : current.count;
    final currentDone = (_counts[current.id] ?? 0).clamp(0, currentTarget);
    final isFavourite = _favourites.contains(current.id);
    final progress = computeSetProgress(_items, _counts);
    final canPrev = index > 0;
    final canNext = index + 1 < _items.length;

    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: _ProgressStrip(
              items: _items,
              counts: _counts,
              currentIndex: index,
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
            child: Row(
              children: [
                Text(
                  '${arabicDigits(index + 1)} من ${arabicDigits(_items.length)}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const Spacer(),
                Text(
                  'أُنجز ${arabicDigits(progress.completedItems)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: progress.isComplete ? extra.accent : extra.muted,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _items.length,
              onPageChanged: (page) {
                _advanceTimer?.cancel();
                setState(() => _index = page);
              },
              itemBuilder: (context, page) {
                final item = _items[page];
                final target = item.count <= 0 ? 1 : item.count;
                final done = (_counts[item.id] ?? 0) >= target;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
                  child: Card(
                    color: scheme.surfaceContainerLow,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.card),
                      side: BorderSide(
                        color: done
                            ? extra.accent.withValues(alpha: 0.45)
                            : scheme.outlineVariant,
                      ),
                    ),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.all(18),
                      child: DhikrText(
                        item.text,
                        style: theme.textTheme.bodyLarge?.copyWith(
                          fontSize: scope.user.readingFontSize,
                          height: 1.9,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _NavIconButton(
                  icon: Icons.arrow_back_rounded,
                  label: 'الذكر السابق',
                  onPressed: canPrev
                      ? () {
                          _advanceTimer?.cancel();
                          _goToPage(
                            index - 1,
                            disableAnimations: disableAnimations,
                          );
                        }
                      : null,
                ),
                const SizedBox(width: 18),
                _FocusCounterRing(
                  done: currentDone,
                  target: currentTarget,
                  onTap: () => _tickItem(current, focusPage: index),
                ),
                const SizedBox(width: 18),
                _NavIconButton(
                  icon: Icons.arrow_forward_rounded,
                  label: 'الذكر التالي',
                  onPressed: canNext
                      ? () {
                          _advanceTimer?.cancel();
                          _goToPage(
                            index + 1,
                            disableAnimations: disableAnimations,
                          );
                        }
                      : null,
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                Semantics(
                  button: true,
                  label: isFavourite ? 'إزالة من المفضلة' : 'إضافة للمفضلة',
                  child: IconButton(
                    tooltip: 'المفضلة',
                    icon: Icon(
                      isFavourite ? Icons.favorite : Icons.favorite_border,
                      color: isFavourite ? extra.accent : null,
                    ),
                    onPressed: () => scope.user.toggleFavoriteDhikr(current.id),
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'تصفير العدّ',
                  child: IconButton(
                    tooltip: 'تصفير العدّ',
                    icon: const Icon(Icons.restart_alt_rounded),
                    onPressed: currentDone > 0
                        ? () => _resetSingle(current)
                        : null,
                  ),
                ),
                IconButton(
                  tooltip: 'إبلاغ عن خطأ',
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: () => showReportDialog(
                    context,
                    ref: 'dhikr ${current.id}',
                    text: current.text,
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'حجم الخط',
                  child: IconButton(
                    tooltip: 'حجم الخط',
                    icon: const Icon(Icons.text_fields_rounded),
                    onPressed: _showFontSizeSheet,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildListMode(BuildContext context, AppScope scope) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final progress = computeSetProgress(_items, _counts);

    return SafeArea(
      top: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadii.pill),
                    child: LinearProgressIndicator(
                      value: progress.progress,
                      minHeight: 5,
                      backgroundColor: scheme.surfaceContainerHighest,
                      color: extra.accent,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  '${arabicDigits(progress.completedItems)}/${arabicDigits(_items.length)}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: progress.isComplete ? extra.accent : extra.muted,
                    fontWeight: FontWeight.w600,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'حجم الخط',
                  child: IconButton(
                    tooltip: 'حجم الخط',
                    icon: const Icon(Icons.text_fields_rounded, size: 20),
                    onPressed: _showFontSizeSheet,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
              itemCount: _items.length + (progress.isComplete ? 1 : 0),
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (context, idx) {
                if (progress.isComplete && idx == 0) {
                  return _CompactCompletionBanner(
                    onBack: () => Navigator.of(context).pop(),
                    onRestart: _restartCategory,
                  );
                }
                final item = _items[progress.isComplete ? idx - 1 : idx];
                final target = item.count <= 0 ? 1 : item.count;
                final done = (_counts[item.id] ?? 0).clamp(0, target);
                final complete = done >= target;
                final isFav = _favourites.contains(item.id);

                return Card(
                  color: scheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.tile),
                    side: BorderSide(
                      color: complete
                          ? extra.accent.withValues(alpha: 0.5)
                          : scheme.outlineVariant,
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 12, 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              DhikrText(
                                item.text,
                                style: theme.textTheme.bodyLarge?.copyWith(
                                  fontSize: scope.user.readingFontSize,
                                  height: 1.85,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Semantics(
                                    button: true,
                                    label: isFav
                                        ? 'إزالة من المفضلة'
                                        : 'إضافة للمفضلة',
                                    child: IconButton(
                                      tooltip: 'المفضلة',
                                      icon: Icon(
                                        isFav
                                            ? Icons.favorite
                                            : Icons.favorite_border,
                                        size: 20,
                                        color: isFav ? extra.accent : null,
                                      ),
                                      onPressed: () => scope.user
                                          .toggleFavoriteDhikr(item.id),
                                    ),
                                  ),
                                  if (done > 0)
                                    Semantics(
                                      button: true,
                                      label: 'تصفير العدّ',
                                      child: IconButton(
                                        tooltip: 'تصفير العدّ',
                                        icon: const Icon(
                                          Icons.restart_alt_rounded,
                                          size: 20,
                                        ),
                                        onPressed: () => _resetSingle(item),
                                      ),
                                    ),
                                  IconButton(
                                    tooltip: 'إبلاغ عن خطأ',
                                    icon: const Icon(
                                      Icons.flag_outlined,
                                      size: 20,
                                    ),
                                    onPressed: () => showReportDialog(
                                      context,
                                      ref: 'dhikr ${item.id}',
                                      text: item.text,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _CounterBox(
                          done: done,
                          target: target,
                          onTap: () => _tickItem(item),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCompletionState(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    return SafeArea(
      top: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 68,
                  height: 68,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: scheme.secondaryContainer,
                  ),
                  child: Icon(
                    Icons.check_rounded,
                    size: 36,
                    color: extra.accent,
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'أتممت ${widget.category.title}',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleLarge,
                ),
                const SizedBox(height: 6),
                Text(
                  '${arabicDigits(_items.length)} من ${arabicDigits(_items.length)}',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: extra.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (_markedChecklist) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: scheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      'تم تسجيلها في مهام اليوم',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: scheme.onSecondaryContainer,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 20),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    FilledButton(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('العودة'),
                    ),
                    OutlinedButton(
                      onPressed: _restartCategory,
                      child: const Text('إعادة البدء'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => setState(() => _showCompletion = false),
                  child: const Text('استعراض الأذكار'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ProgressStrip extends StatelessWidget {
  const _ProgressStrip({
    required this.items,
    required this.counts,
    required this.currentIndex,
  });

  final List<DhikrItem> items;
  final Map<String, int> counts;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final extra = AppColors.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);

    if (items.length > 24) {
      final progress = computeSetProgress(items, counts);
      return ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.pill),
        child: LinearProgressIndicator(
          value: progress.progress,
          minHeight: 4,
          backgroundColor: scheme.surfaceContainerHighest,
          color: extra.accent,
        ),
      );
    }

    return Row(
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(width: 2.5),
          Expanded(
            child: AnimatedContainer(
              duration: duration,
              height: i == currentIndex ? 5 : 4,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadii.pill),
                color: _segmentColor(i, scheme, extra),
              ),
            ),
          ),
        ],
      ],
    );
  }

  Color _segmentColor(int index, ColorScheme scheme, AppColors extra) {
    final item = items[index];
    final target = item.count <= 0 ? 1 : item.count;
    final done = (counts[item.id] ?? 0) >= target;
    if (done) return extra.accent;
    if (index == currentIndex) return scheme.primary;
    return scheme.surfaceContainerHighest;
  }
}

class _FocusCounterRing extends StatelessWidget {
  const _FocusCounterRing({
    required this.done,
    required this.target,
    required this.onTap,
  });

  final int done;
  final int target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final complete = done >= target;
    final value = target <= 0 ? 1.0 : (done / target).clamp(0.0, 1.0);

    return TactilePress(
      pressedScale: 0.94,
      child: Semantics(
        button: true,
        label: 'العدّاد ${arabicDigits(done)} من ${arabicDigits(target)}',
        child: Material(
          color: Colors.transparent,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            customBorder: const CircleBorder(),
            child: AdhkarProgressRing(
              value: value,
              size: 108,
              strokeWidth: 7,
              progressColor: complete ? extra.accent : scheme.primary,
              trackColor: scheme.surfaceContainerHighest,
              fillColor: complete
                  ? scheme.secondaryContainer.withValues(alpha: 0.6)
                  : scheme.surfaceContainerLow,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${arabicDigits(done)} / ${arabicDigits(target)}',
                        style: theme.textTheme.titleLarge?.copyWith(
                          color: complete ? extra.accent : scheme.onSurface,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        complete ? 'تم' : 'اضغط للعدّ',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: complete ? extra.accent : extra.muted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Tooltip(
        message: label,
        child: Material(
          color: enabled
              ? scheme.surfaceContainerLow
              : scheme.surfaceContainer.withValues(alpha: 0.5),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.tile),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed,
            child: SizedBox(
              width: 48,
              height: 48,
              child: Icon(
                icon,
                color: enabled
                    ? scheme.onSurface
                    : scheme.onSurface.withValues(alpha: 0.35),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A square beside the dhikr: one tap each time it is said.
class _CounterBox extends StatelessWidget {
  const _CounterBox({
    required this.done,
    required this.target,
    required this.onTap,
  });

  final int done;
  final int target;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final complete = done >= target;
    final value = target <= 0 ? 1.0 : (done / target).clamp(0.0, 1.0);

    return TactilePress(
      pressedScale: 0.94,
      child: Semantics(
        button: true,
        label: 'العدّاد ${arabicDigits(done)} من ${arabicDigits(target)}',
        child: Material(
          color: complete
              ? scheme.secondaryContainer
              : scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(AppRadii.tile),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox.square(
              dimension: 72,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AdhkarProgressRing(
                      value: value,
                      size: 34,
                      strokeWidth: 3,
                      progressColor: complete ? extra.accent : scheme.primary,
                      trackColor: scheme.surfaceContainerHighest,
                      child: complete
                          ? Icon(
                              Icons.check_rounded,
                              size: 18,
                              color: extra.accent,
                            )
                          : null,
                    ),
                    const SizedBox(height: 4),
                    Flexible(
                      child: FittedBox(
                        child: Text(
                          '${arabicDigits(done)} / ${arabicDigits(target)}',
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: complete
                                ? scheme.onSecondaryContainer
                                : scheme.onSurface,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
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

class _CompactCompletionBanner extends StatelessWidget {
  const _CompactCompletionBanner({
    required this.onBack,
    required this.onRestart,
  });

  final VoidCallback onBack;
  final VoidCallback onRestart;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    return Card(
      color: scheme.secondaryContainer.withValues(alpha: 0.65),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        side: BorderSide(color: extra.accent.withValues(alpha: 0.45)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.check_circle_rounded, color: extra.accent, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'أتممت جميع الأذكار اليوم',
                    style: theme.textTheme.titleSmall,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(onPressed: onBack, child: const Text('العودة')),
                OutlinedButton(
                  onPressed: onRestart,
                  child: const Text('إعادة البدء'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FontSizeSheet extends StatefulWidget {
  const _FontSizeSheet({required this.initialSize, required this.onCommit});

  final double initialSize;
  final ValueChanged<double> onCommit;

  @override
  State<_FontSizeSheet> createState() => _FontSizeSheetState();
}

class _FontSizeSheetState extends State<_FontSizeSheet> {
  late double _size = widget.initialSize;

  void _step(double delta) {
    final next = (_size + delta).clamp(18.0, 40.0);
    if (next == _size) return;
    setState(() => _size = next);
    widget.onCommit(next);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final extra = AppColors.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text('حجم الخط', style: theme.textTheme.titleMedium),
                ),
                Text(
                  arabicDigits(_size.round()),
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: extra.accent,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Semantics(
                  button: true,
                  label: 'تصغير الخط',
                  child: IconButton(
                    tooltip: 'تصغير الخط',
                    icon: const Icon(Icons.remove_rounded),
                    onPressed: _size > 18 ? () => _step(-2) : null,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: _size,
                    min: 18,
                    max: 40,
                    divisions: 11,
                    label: arabicDigits(_size.round()),
                    onChanged: (v) => setState(() => _size = v),
                    onChangeEnd: widget.onCommit,
                  ),
                ),
                Semantics(
                  button: true,
                  label: 'تكبير الخط',
                  child: IconButton(
                    tooltip: 'تكبير الخط',
                    icon: const Icon(Icons.add_rounded),
                    onPressed: _size < 40 ? () => _step(2) : null,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

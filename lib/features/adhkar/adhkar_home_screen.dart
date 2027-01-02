/// Calm, compact adhkar hub: time-of-day "now" card, 4-set progress grid,
/// tasbih entry, search, favourites, and dense list of all 132 categories.
library;

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/tasbih.dart';
import '../../theme/app_theme.dart';
import '../../theme/sky.dart';
import '../tasbih/tasbih_screen.dart';
import 'adhkar_category_screen.dart';
import 'adhkar_logic.dart';
import 'adhkar_ring.dart';
import 'dhikr_text.dart';

class AdhkarHomeScreen extends StatefulWidget {
  const AdhkarHomeScreen({super.key});

  @override
  State<AdhkarHomeScreen> createState() => _AdhkarHomeScreenState();
}

class _AdhkarHomeScreenState extends State<AdhkarHomeScreen> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  AppScope? _scope;
  List<AdhkarCategory>? _categories;
  Map<int, AdhkarSetProgress> _progress = const {};
  List<DhikrItem> _favourites = const [];
  int _tasbihToday = 0;
  bool _loaded = false;
  Object? _error;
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
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final scope = _scope;
    if (scope == null) return;
    final request = ++_request;
    try {
      final categories = _categories ??= await scope.adhkar.categories();
      final today = logicalDay(scope.user.prayerConfig, scope.clock());
      final counts = await scope.user.dhikrCounts(today);
      final countedItems = await scope.adhkar.itemsByIds(counts.keys);
      final favIds = await scope.user.favoriteDhikr();
      final favourites = await scope.adhkar.itemsByIds(favIds);
      if (!mounted || request != _request) return;
      setState(() {
        _progress = computeAllCategoryProgress(
          categories,
          countedItems,
          counts,
        );
        _favourites = favourites;
        _tasbihToday = tasbihTotal(counts);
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

  void _openCategory(AdhkarCategory category, {String? initialItemId}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AdhkarCategoryScreen(
          category: category,
          initialItemId: initialItemId,
        ),
      ),
    );
  }

  void _openTasbih() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const TasbihScreen()));
  }

  IconData _iconForSeed(String? seed) => switch (seed) {
    kSeedMorning => Icons.wb_twilight_rounded,
    kSeedEvening => Icons.nights_stay_outlined,
    kSeedBeforeSleep => Icons.bedtime_outlined,
    kSeedOnWaking => Icons.wb_sunny_outlined,
    kSeedAfterPrayer => Icons.mosque_outlined,
    _ => Icons.auto_awesome_outlined,
  };

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('الأذكار')),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? const Center(child: Text('تعذّر تحميل الأذكار.'))
          : _buildContent(context, scope, theme, scheme, extra),
    );
  }

  Widget _buildContent(
    BuildContext context,
    AppScope scope,
    ThemeData theme,
    ColorScheme scheme,
    AppColors extra,
  ) {
    final categories = _categories ?? const <AdhkarCategory>[];
    final byId = {for (final c in categories) c.id: c};
    final bySeed = {
      for (final c in categories)
        if (c.seed != null) c.seed!: c,
    };

    final now = scope.clock();
    final config = scope.user.prayerConfig;
    final period = currentPeriod(config, now);
    final prayerDay = prayerDayFor(config, now);
    final sky = Sky.at(now, prayerDay);
    final nowChoice = selectNowAdhkar(period, now);
    final nowCategory = bySeed[nowChoice.seed] ?? categories.firstOrNull;
    final mainSets = [
      for (final seed in kMainAdhkarSeeds)
        if (bySeed[seed] != null) bySeed[seed]!,
    ];

    final searching = _query.trim().isNotEmpty;
    final visibleCategories = searching
        ? filterCategoriesByTitle(categories, _query)
        : categories;

    final List<Widget> topSections = <Widget>[
      _SearchField(
        controller: _search,
        query: _query,
        onChanged: (value) => setState(() => _query = value),
        onClear: () {
          _search.clear();
          setState(() => _query = '');
        },
      ),
      if (!searching) ...[
        if (nowCategory != null) ...[
          const SizedBox(height: 10),
          RevealIn(
            order: 0,
            child: _NowAdhkarCard(
              choice: nowChoice,
              category: nowCategory,
              progress: _progress[nowCategory.id] ?? AdhkarSetProgress.empty,
              sky: sky,
              onOpen: () => _openCategory(nowCategory),
            ),
          ),
        ],
        if (mainSets.isNotEmpty) ...[
          const SizedBox(height: 12),
          RevealIn(
            order: 1,
            child: _MainSetsGrid(
              categories: mainSets,
              activeSeed: nowChoice.seed,
              progressById: _progress,
              iconForSeed: _iconForSeed,
              onOpen: _openCategory,
            ),
          ),
        ],
        const SizedBox(height: 10),
        RevealIn(
          order: 2,
          child: _TasbihEntryTile(todayTotal: _tasbihToday, onTap: _openTasbih),
        ),
        if (_favourites.isNotEmpty) ...[
          const SizedBox(height: 14),
          const SectionHeader(
            title: 'المفضلة',
            icon: Icons.favorite_outline_rounded,
          ),
          const SizedBox(height: 8),
          for (var i = 0; i < _favourites.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _FavouriteTile(
              item: _favourites[i],
              categoryTitle: byId[_favourites[i].categoryId]?.title,
              onTap: () {
                final cat = byId[_favourites[i].categoryId];
                if (cat != null) {
                  _openCategory(cat, initialItemId: _favourites[i].id);
                }
              },
            ),
          ],
        ],
      ],
      const SizedBox(height: 14),
      SectionHeader(
        title: searching ? 'نتائج البحث' : 'كل الأذكار',
        icon: searching
            ? Icons.search_rounded
            : Icons.format_list_bulleted_rounded,
        action: Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            arabicDigits(visibleCategories.length),
            style: theme.textTheme.labelSmall?.copyWith(
              color: extra.muted,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      if (searching && visibleCategories.isEmpty)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              'لا نتائج مطابقة.',
              style: theme.textTheme.bodyMedium?.copyWith(color: extra.muted),
            ),
          ),
        ),
    ];

    final headerCount = topSections.length;
    final totalItems = headerCount + visibleCategories.length;

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      itemCount: totalItems,
      itemBuilder: (context, index) {
        if (index < headerCount) return topSections[index];
        final catIndex = index - headerCount;
        final category = visibleCategories[catIndex];
        final isFirst = catIndex == 0;
        final isLast = catIndex == visibleCategories.length - 1;
        return _DenseCategoryRow(
          category: category,
          progress: _progress[category.id] ?? AdhkarSetProgress.empty,
          isFirst: isFirst,
          isLast: isLast,
          onTap: () => _openCategory(category),
        );
      },
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.query,
    required this.onChanged,
    required this.onClear,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String> onChanged;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        isDense: true,
        hintText: 'ابحث في الأذكار',
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        prefixIcon: Icon(
          Icons.search_rounded,
          size: 20,
          color: scheme.onSurfaceVariant,
        ),
        suffixIcon: query.isEmpty
            ? null
            : Semantics(
                button: true,
                label: 'مسح البحث',
                child: IconButton(
                  tooltip: 'مسح البحث',
                  icon: const Icon(Icons.close_rounded, size: 20),
                  onPressed: onClear,
                ),
              ),
      ),
    );
  }
}

class _NowAdhkarCard extends StatelessWidget {
  const _NowAdhkarCard({
    required this.choice,
    required this.category,
    required this.progress,
    required this.sky,
    required this.onOpen,
  });

  final NowAdhkarChoice choice;
  final AdhkarCategory category;
  final AdhkarSetProgress progress;
  final Sky sky;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final mutedOn = sky.onColor.withValues(alpha: 0.78);
    final buttonLabel = progress.isComplete
        ? 'عرض'
        : progress.hasStarted
        ? 'متابعة'
        : 'ابدأ';
    final statusLine = progress.isComplete
        ? 'أُتمّت اليوم'
        : progress.hasStarted
        ? '${arabicDigits(progress.completedItems)} من ${arabicDigits(category.itemCount)}'
        : '${arabicDigits(category.itemCount)} ذكراً';

    final stackAction =
        MediaQuery.sizeOf(context).width < 340 ||
        MediaQuery.textScalerOf(context).scale(14) >= 20;

    final ring = AdhkarProgressRing(
      value: progress.progress,
      size: 50,
      strokeWidth: 4.5,
      progressColor: sky.highlight,
      trackColor: sky.panel,
      child: progress.isComplete
          ? Icon(Icons.check_rounded, size: 22, color: sky.highlight)
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Text(
                  '${arabicDigits((progress.progress * 100).round())}٪',
                  style: text.labelSmall?.copyWith(
                    color: sky.onColor,
                    fontWeight: FontWeight.w700,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
    );

    final actionButton = FilledButton(
      onPressed: onOpen,
      style: FilledButton.styleFrom(
        backgroundColor: sky.bright ? BrandPalette.navy : BrandPalette.amber,
        foregroundColor: sky.bright ? BrandPalette.cream : BrandPalette.navy,
        minimumSize: const Size(76, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
      ),
      child: Text(buttonLabel),
    );

    final info = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: sky.panel,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          ),
          child: Text(
            choice.badge,
            style: text.labelSmall?.copyWith(
              color: sky.onColor,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          choice.title,
          style: text.titleMedium?.copyWith(color: sky.onColor),
        ),
        const SizedBox(height: 2),
        Text(statusLine, style: text.bodySmall?.copyWith(color: mutedOn)),
      ],
    );

    return TactilePress(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadii.card),
        child: CustomPaint(
          painter: SkyPainter(sky, body: const Offset(0.14, 0.34)),
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              onTap: onOpen,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: stackAction
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              ring,
                              const SizedBox(width: 12),
                              Expanded(child: info),
                            ],
                          ),
                          const SizedBox(height: 10),
                          actionButton,
                        ],
                      )
                    : Row(
                        children: [
                          ring,
                          const SizedBox(width: 12),
                          Expanded(child: info),
                          const SizedBox(width: 10),
                          actionButton,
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

class _MainSetsGrid extends StatelessWidget {
  const _MainSetsGrid({
    required this.categories,
    required this.activeSeed,
    required this.progressById,
    required this.iconForSeed,
    required this.onOpen,
  });

  final List<AdhkarCategory> categories;
  final String activeSeed;
  final Map<int, AdhkarSetProgress> progressById;
  final IconData Function(String?) iconForSeed;
  final ValueChanged<AdhkarCategory> onOpen;

  @override
  Widget build(BuildContext context) {
    final singleColumn =
        MediaQuery.sizeOf(context).width < 300 ||
        MediaQuery.textScalerOf(context).scale(14) >= 26;

    Widget tile(AdhkarCategory category) {
      final theme = Theme.of(context);
      final scheme = theme.colorScheme;
      final extra = AppColors.of(context);
      final prog = progressById[category.id] ?? AdhkarSetProgress.empty;
      final isActive = category.seed == activeSeed;
      final borderColor = prog.isComplete
          ? extra.accent.withValues(alpha: 0.65)
          : isActive
          ? scheme.primary.withValues(alpha: 0.4)
          : scheme.outlineVariant;

      return TactilePress(
        child: Card(
          color: scheme.surfaceContainerLow,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.tile),
            side: BorderSide(color: borderColor),
          ),
          child: InkWell(
            onTap: () => onOpen(category),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      IconBadge(
                        icon: prog.isComplete
                            ? Icons.check_rounded
                            : iconForSeed(category.seed),
                        backgroundColor: prog.isComplete
                            ? extra.accent
                            : scheme.secondaryContainer,
                        foregroundColor: prog.isComplete
                            ? scheme.onSecondary
                            : scheme.onSecondaryContainer,
                        size: 32,
                        iconSize: 17,
                        radius: 10,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              category.title,
                              style: theme.textTheme.labelLarge,
                            ),
                            Text(
                              '${arabicDigits(prog.completedItems)} من ${arabicDigits(category.itemCount)}',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: prog.hasStarted
                                    ? extra.accent
                                    : extra.muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                LinearProgressIndicator(
                  value: prog.progress,
                  minHeight: 3,
                  backgroundColor: scheme.surfaceContainerHighest,
                  color: extra.accent,
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (singleColumn) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < categories.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            tile(categories[i]),
          ],
        ],
      );
    }

    return Column(
      children: [
        for (var i = 0; i < categories.length; i += 2) ...[
          if (i > 0) const SizedBox(height: 8),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: tile(categories[i])),
                // An odd one out takes the whole row.
                if (i + 1 < categories.length) ...[
                  const SizedBox(width: 8),
                  Expanded(child: tile(categories[i + 1])),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _TasbihEntryTile extends StatelessWidget {
  const _TasbihEntryTile({required this.todayTotal, required this.onTap});

  final int todayTotal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    return TactilePress(
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.tile),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              child: Row(
                children: [
                  IconBadge(
                    icon: Icons.radio_button_checked_rounded,
                    backgroundColor: scheme.primaryContainer,
                    foregroundColor: scheme.onPrimaryContainer,
                    size: 36,
                    iconSize: 19,
                    radius: 11,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('السبحة', style: theme.textTheme.titleSmall),
                        Text(
                          todayTotal > 0
                              ? 'إجمالي اليوم: ${arabicDigits(todayTotal)}'
                              : 'عدّاد التسبيح الرقمي',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: extra.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: extra.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _FavouriteTile extends StatelessWidget {
  const _FavouriteTile({
    required this.item,
    required this.categoryTitle,
    required this.onTap,
  });

  final DhikrItem item;
  final String? categoryTitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    return TactilePress(
      child: Card(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.tile),
          side: BorderSide(color: scheme.outlineVariant),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                DhikrText(item.text, style: theme.textTheme.bodyMedium),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (categoryTitle != null)
                      Text(
                        categoryTitle!,
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: extra.muted,
                        ),
                      ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(AppRadii.pill),
                      ),
                      child: Text(
                        arabicDigits(item.count),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: extra.muted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DenseCategoryRow extends StatelessWidget {
  const _DenseCategoryRow({
    required this.category,
    required this.progress,
    required this.isFirst,
    required this.isLast,
    required this.onTap,
  });

  final AdhkarCategory category;
  final AdhkarSetProgress progress;
  final bool isFirst;
  final bool isLast;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final radius = BorderRadius.vertical(
      top: isFirst ? const Radius.circular(AppRadii.tile) : Radius.zero,
      bottom: isLast ? const Radius.circular(AppRadii.tile) : Radius.zero,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: radius,
        border: Border(
          left: BorderSide(color: scheme.outlineVariant),
          right: BorderSide(color: scheme.outlineVariant),
          top: isFirst
              ? BorderSide(color: scheme.outlineVariant)
              : BorderSide.none,
          bottom: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 50),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  if (progress.isComplete) ...[
                    Icon(
                      Icons.check_circle_rounded,
                      size: 16,
                      color: extra.accent,
                    ),
                    const SizedBox(width: 8),
                  ] else if (progress.hasStarted) ...[
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: extra.accent,
                      ),
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(
                      category.title,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: progress.hasStarted
                          ? scheme.secondaryContainer
                          : scheme.surfaceContainerHigh,
                      borderRadius: BorderRadius.circular(AppRadii.pill),
                    ),
                    child: Text(
                      progress.hasStarted
                          ? '${arabicDigits(progress.completedItems)}/${arabicDigits(category.itemCount)}'
                          : arabicDigits(category.itemCount),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: progress.hasStarted
                            ? scheme.onSecondaryContainer
                            : extra.muted,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: extra.muted,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pure progress, resume, time-of-day, search and checklist rules for adhkar.
library;

import '../../core/arabic_search.dart';
import '../../data/adhkar_repository.dart';
import '../../data/prayer/prayer_kind.dart';

const String kSeedMorning = 'morning';
const String kSeedEvening = 'evening';
const String kSeedBeforeSleep = 'before_sleep';
const String kSeedOnWaking = 'on_waking';
const String kSeedAfterPrayer = 'after_prayer';
const String kSeedVirtues = 'virtues';
const String kSeedSalawat = 'salawat';

/// The primary sets shown in the compact grid on the adhkar home screen.
const List<String> kMainAdhkarSeeds = <String>[
  kSeedMorning,
  kSeedEvening,
  kSeedBeforeSleep,
  kSeedAfterPrayer,
  kSeedOnWaking,
];

/// Today's progress across a single adhkar category.
class AdhkarSetProgress {
  const AdhkarSetProgress({
    required this.completedItems,
    required this.totalItems,
    required this.progress,
    required this.hasStarted,
  });

  static const AdhkarSetProgress empty = AdhkarSetProgress(
    completedItems: 0,
    totalItems: 0,
    progress: 0,
    hasStarted: false,
  );

  final int completedItems;
  final int totalItems;

  /// Smooth completion fraction in [0, 1], weighting each item equally.
  final double progress;
  final bool hasStarted;

  bool get isComplete => totalItems > 0 && completedItems >= totalItems;
}

/// Computes progress for a category given its full list of [items] and today's
/// [counts].
AdhkarSetProgress computeSetProgress(
  List<DhikrItem> items,
  Map<String, int> counts,
) {
  if (items.isEmpty) return AdhkarSetProgress.empty;
  var completed = 0;
  var sumFraction = 0.0;
  var started = false;
  for (final item in items) {
    final target = item.count <= 0 ? 1 : item.count;
    final done = (counts[item.id] ?? 0).clamp(0, target);
    if (done > 0) started = true;
    if (done >= target) completed++;
    sumFraction += done / target;
  }
  return AdhkarSetProgress(
    completedItems: completed,
    totalItems: items.length,
    progress: (sumFraction / items.length).clamp(0.0, 1.0),
    hasStarted: started,
  );
}

/// Computes progress for every category in [categories] using only the
/// [countedItems] that have non-zero entries in [counts].
Map<int, AdhkarSetProgress> computeAllCategoryProgress(
  List<AdhkarCategory> categories,
  List<DhikrItem> countedItems,
  Map<String, int> counts,
) {
  final byCategory = <int, List<DhikrItem>>{};
  for (final item in countedItems) {
    (byCategory[item.categoryId] ??= <DhikrItem>[]).add(item);
  }
  return {
    for (final category in categories)
      category.id: _progressFromCounted(
        totalItems: category.itemCount,
        countedItems: byCategory[category.id] ?? const <DhikrItem>[],
        counts: counts,
      ),
  };
}

AdhkarSetProgress _progressFromCounted({
  required int totalItems,
  required List<DhikrItem> countedItems,
  required Map<String, int> counts,
}) {
  if (totalItems <= 0) return AdhkarSetProgress.empty;
  var completed = 0;
  var sumFraction = 0.0;
  var started = false;
  for (final item in countedItems) {
    final target = item.count <= 0 ? 1 : item.count;
    final done = (counts[item.id] ?? 0).clamp(0, target);
    if (done > 0) started = true;
    if (done >= target) completed++;
    sumFraction += done / target;
  }
  return AdhkarSetProgress(
    completedItems: completed,
    totalItems: totalItems,
    progress: (sumFraction / totalItems).clamp(0.0, 1.0),
    hasStarted: started,
  );
}

/// [items] in [order] of ids. Items the order does not name keep their place
/// after those it does.
List<DhikrItem> orderedItems(List<DhikrItem> items, Iterable<String> order) {
  final byId = {for (final item in items) item.id: item};
  return [for (final id in order) ?byId.remove(id), ...byId.values];
}

/// Index of the first unfinished dhikr in [items], or 0 when all are finished
/// or [items] is empty.
int firstUnfinishedIndex(List<DhikrItem> items, Map<String, int> counts) {
  for (var i = 0; i < items.length; i++) {
    final target = items[i].count <= 0 ? 1 : items[i].count;
    final done = counts[items[i].id] ?? 0;
    if (done < target) return i;
  }
  return 0;
}

/// Initial page index when opening a category: honours [initialItemId] if
/// present in [items], otherwise resumes at [firstUnfinishedIndex].
int initialReaderIndex(
  List<DhikrItem> items,
  Map<String, int> counts, {
  String? initialItemId,
}) {
  if (items.isEmpty) return 0;
  if (initialItemId != null) {
    final found = items.indexWhere((item) => item.id == initialItemId);
    if (found >= 0) return found;
  }
  return firstUnfinishedIndex(items, counts);
}

/// Time-appropriate set highlighted on the adhkar home screen.
class NowAdhkarChoice {
  const NowAdhkarChoice({
    required this.seed,
    required this.title,
    required this.badge,
  });

  final String seed;
  final String title;
  final String badge;
}

/// Picks the set that fits the current prayer [period] and local time [now].
NowAdhkarChoice selectNowAdhkar(PrayerKind period, DateTime now) =>
    switch (period) {
      PrayerKind.fajr || PrayerKind.sunrise => const NowAdhkarChoice(
        seed: kSeedMorning,
        title: 'أذكار الصباح',
        badge: 'وقت الصباح',
      ),
      PrayerKind.dhuhr => const NowAdhkarChoice(
        seed: kSeedAfterPrayer,
        title: 'أذكار بعد الصلاة',
        badge: 'بعد الظهر',
      ),
      PrayerKind.asr || PrayerKind.maghrib => const NowAdhkarChoice(
        seed: kSeedEvening,
        title: 'أذكار المساء',
        badge: 'وقت المساء',
      ),
      PrayerKind.isha => NowAdhkarChoice(
        seed: kSeedBeforeSleep,
        title: 'أذكار النوم',
        badge: now.hour < 4 ? 'وقت الليل' : 'قبل النوم',
      ),
    };

/// Daily checklist item id to mark when a category with [seed] is completed,
/// or null if that category/time has no matching checklist row.
String? checklistIdForCompletedSeed(
  String? seed, {
  required DateTime now,
  required PrayerKind period,
}) => switch (seed) {
  kSeedMorning => 'adhkar:morning',
  kSeedEvening => 'adhkar:evening',
  kSeedBeforeSleep => 'adhkar:sleep',
  kSeedAfterPrayer =>
    period == PrayerKind.sunrise ? null : 'after:${period.name}',
  _ => null,
};

/// Filters [categories] by title using normalized Arabic matching (display
/// titles remain untouched).
List<AdhkarCategory> filterCategoriesByTitle(
  List<AdhkarCategory> categories,
  String query,
) {
  final normalized = normalizeArabicForSearch(query);
  if (normalized.isEmpty) return categories;
  return [
    for (final category in categories)
      if (normalizeArabicForSearch(category.title).contains(normalized))
        category,
  ];
}

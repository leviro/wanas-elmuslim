/// Pure counting, target persistence and round calculations for Tasbih.
library;

import '../../core/dates.dart';

export '../../data/tasbih.dart';

/// Setting key storing the phrase the user last counted.
const String kTasbihPhraseSettingKey = 'tasbih_phrase';

/// `off` keeps the count silent. The touch feedback stays.
const String kTasbihSoundSettingKey = 'tasbih_sound';

/// `off` when the sebha should not vibrate.
const String kTasbihVibrationSettingKey = 'tasbih_vibration';

/// Very large target passed to `UserStore.tickDhikr` so counting never caps out.
const int kTasbihMaxTarget = 1000000000;

/// Setting key storing the user's chosen tasbih target.
const String kTasbihTargetSettingKey = 'tasbih_target';

/// Target choices supported by the digital tasbih counter.
enum TasbihTarget {
  t33(33, '33'),
  t99(99, '99'),
  t100(100, '100'),
  open(null, 'open');

  const TasbihTarget(this.count, this.storageValue);

  /// Target per round, or null for open counting.
  final int? count;

  /// Value written to `UserStore.setSetting`.
  final String storageValue;

  String get label => count == null ? 'مفتوح' : arabicDigits(count!);

  static TasbihTarget parse(String? raw) => switch (raw) {
    '33' => TasbihTarget.t33,
    '99' => TasbihTarget.t99,
    '100' => TasbihTarget.t100,
    'open' => TasbihTarget.open,
    _ => TasbihTarget.t33,
  };
}

/// Derived visual state for [todayTotal] taps under [target].
class TasbihSnapshot {
  const TasbihSnapshot({
    required this.todayTotal,
    required this.displayCount,
    required this.rounds,
    required this.ringProgress,
    required this.justCompletedRound,
  });

  final int todayTotal;

  /// Count shown inside the ring (1..target while in a round, 0 at start, or
  /// [todayTotal] in open mode).
  final int displayCount;

  /// Completed rounds today for a finite target (0 in open mode).
  final int rounds;

  /// Fill ratio in [0, 1] for the progress ring.
  final double ringProgress;

  /// True when [todayTotal] sits exactly on a finite round boundary (> 0).
  final bool justCompletedRound;
}

TasbihSnapshot computeTasbihSnapshot({
  required int todayTotal,
  required TasbihTarget target,
}) {
  final safeTotal = todayTotal < 0 ? 0 : todayTotal;
  final limit = target.count;
  if (limit == null) {
    final cycle = safeTotal == 0 ? 0.0 : ((safeTotal - 1) % 100 + 1) / 100.0;
    return TasbihSnapshot(
      todayTotal: safeTotal,
      displayCount: safeTotal,
      rounds: 0,
      ringProgress: cycle,
      justCompletedRound: false,
    );
  }
  if (safeTotal == 0) {
    return const TasbihSnapshot(
      todayTotal: 0,
      displayCount: 0,
      rounds: 0,
      ringProgress: 0,
      justCompletedRound: false,
    );
  }
  final rounds = safeTotal ~/ limit;
  final remainder = safeTotal % limit;
  final atBoundary = remainder == 0;
  final display = atBoundary ? limit : remainder;
  return TasbihSnapshot(
    todayTotal: safeTotal,
    displayCount: display,
    rounds: rounds,
    ringProgress: display / limit,
    justCompletedRound: atBoundary,
  );
}

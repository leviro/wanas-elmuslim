/// The pure parts of memorising a hadith: what is learnt, how it is hidden or
/// broken up, and when it comes back for review.
library;

import 'dart:convert';
import 'dart:math';

import '../../core/dates.dart';

/// The Prophet's words, between the quotation marks. The chain of names before
/// them is read, not memorised.
String matnOf(String text) {
  final quoted = [
    for (final m in RegExp('«([^»]*)»').allMatches(text)) m[1]!.trim(),
  ];
  return quoted.isEmpty ? text.trim() : quoted.join(' ');
}

List<String> wordsOf(String text) =>
    text.split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

/// Which words are hidden: every fourth, spread over the whole text, never
/// more than twelve.
List<int> blanksFor(int words) {
  if (words == 0) return const [];
  final wanted = max(1, min(12, words ~/ 4));
  final step = words / wanted;
  return [
    for (var i = 0; i < wanted; i++)
      min(words - 1, (i * step + step / 2).floor()),
  ];
}

/// The text as short pieces to put back in order: split at the stops, with at
/// most eight pieces.
List<String> piecesOf(String text) {
  var pieces = [
    for (final p in text.split(RegExp('(?<=[،.؛:؟!])')))
      if (p.trim().isNotEmpty) p.trim(),
  ];
  // A long stretch with no stop is cut every six words.
  pieces = [
    for (final piece in pieces)
      for (var w = wordsOf(piece), i = 0; i < w.length; i += 6)
        w.sublist(i, min(i + 6, w.length)).join(' '),
  ];
  while (pieces.length > 8) {
    // Join the shortest neighbouring pair.
    var at = 0;
    var best = 1 << 30;
    for (var i = 0; i + 1 < pieces.length; i++) {
      final length = pieces[i].length + pieces[i + 1].length;
      if (length < best) (at, best) = (i, length);
    }
    pieces.replaceRange(at, at + 2, ['${pieces[at]} ${pieces[at + 1]}']);
  }
  return pieces;
}

/// A fixed shuffle that never leaves the original order, unless there is only
/// one item.
List<int> scrambled(int count, int seed) {
  final order = [for (var i = 0; i < count; i++) i];
  final random = Random(seed);
  do {
    order.shuffle(random);
  } while (count > 1 && _sorted(order));
  return order;
}

bool _sorted(List<int> order) {
  for (var i = 0; i < order.length; i++) {
    if (order[i] != i) return false;
  }
  return true;
}

/// Days until a memorised hadith is asked again, growing with each success.
const List<int> kReviewDays = [1, 3, 7, 14, 30, 60];

/// Where one hadith stands. [level] 0 is untouched; 4 is memorised.
class HadithProgress {
  const HadithProgress({this.level = 0, this.box = 0, this.due});

  final int level;
  final int box;

  /// Day key from which a review is due.
  final String? due;

  bool get memorised => level >= 4;

  bool dueOn(DateTime day) =>
      memorised && due != null && due!.compareTo(formatLocalDay(day)) <= 0;

  /// After a recall on [day]: the next review further off when it was [known],
  /// tomorrow when it was not.
  HadithProgress recalled(bool known, DateTime day) {
    final box = known ? min(this.box + 1, kReviewDays.length - 1) : 0;
    final days = known && !memorised ? kReviewDays.first : kReviewDays[box];
    return HadithProgress(
      level: known ? 4 : 3,
      box: known && !memorised ? 0 : box,
      due: known
          ? formatLocalDay(DateTime(day.year, day.month, day.day + days))
          : null,
    );
  }

  HadithProgress reached(int level) => level <= this.level
      ? this
      : HadithProgress(level: level, box: box, due: due);
}

/// Setting key holding the progress of every hadith.
const String kNawawiSettingKey = 'nawawi';

Map<int, HadithProgress> decodeProgress(String? raw) {
  if (raw == null) return {};
  try {
    final json = jsonDecode(raw) as Map<String, Object?>;
    return {
      for (final MapEntry(:key, :value) in json.entries)
        if (int.tryParse(key) case final number?)
          if (value case [final int level, final int box, final String? due])
            number: HadithProgress(level: level, box: box, due: due),
    };
  } on FormatException {
    return {};
  } on TypeError {
    return {};
  }
}

String encodeProgress(Map<int, HadithProgress> progress) => jsonEncode({
  for (final MapEntry(:key, :value) in progress.entries)
    '$key': [value.level, value.box, value.due],
});

/// One ayah and one dhikr a day, the same all day on every phone.
library;

import 'adhkar_repository.dart';
import 'quran_models.dart';

/// Ayat that stand on their own and call to worship, patience and hope. The
/// text comes from the Quran database; only the places are listed here.
const List<AyahRef> kDailyAyat = [
  AyahRef(2, 45),
  AyahRef(2, 110),
  AyahRef(2, 152),
  AyahRef(2, 153),
  AyahRef(2, 186),
  AyahRef(2, 286),
  AyahRef(3, 31),
  AyahRef(3, 134),
  AyahRef(3, 139),
  AyahRef(3, 159),
  AyahRef(3, 173),
  AyahRef(3, 200),
  AyahRef(4, 103),
  AyahRef(6, 162),
  AyahRef(7, 205),
  AyahRef(8, 2),
  AyahRef(9, 51),
  AyahRef(10, 58),
  AyahRef(11, 88),
  AyahRef(11, 114),
  AyahRef(12, 87),
  AyahRef(13, 28),
  AyahRef(14, 7),
  AyahRef(15, 49),
  AyahRef(16, 97),
  AyahRef(16, 128),
  AyahRef(17, 9),
  AyahRef(17, 23),
  AyahRef(18, 10),
  AyahRef(18, 46),
  AyahRef(20, 25),
  AyahRef(20, 114),
  AyahRef(21, 87),
  AyahRef(23, 1),
  AyahRef(25, 63),
  AyahRef(29, 45),
  AyahRef(29, 69),
  AyahRef(31, 17),
  AyahRef(33, 41),
  AyahRef(33, 56),
  AyahRef(39, 53),
  AyahRef(40, 60),
  AyahRef(41, 30),
  AyahRef(47, 7),
  AyahRef(49, 13),
  AyahRef(50, 16),
  AyahRef(51, 56),
  AyahRef(57, 4),
  AyahRef(58, 11),
  AyahRef(59, 18),
  AyahRef(62, 10),
  AyahRef(64, 11),
  AyahRef(65, 3),
  AyahRef(67, 2),
  AyahRef(73, 8),
  AyahRef(87, 14),
  AyahRef(93, 5),
  AyahRef(94, 5),
];

/// Counts days, so that each date gets the next entry of a list.
int dayNumber(DateTime date) => DateTime.utc(
  date.year,
  date.month,
  date.day,
).difference(DateTime.utc(2026)).inDays;

AyahRef ayahOfDay(DateTime date) =>
    kDailyAyat[dayNumber(date) % kDailyAyat.length];

/// The day's dhikr and the category that holds it.
Future<({AdhkarCategory category, DhikrItem dhikr})> dhikrOfDay(
  AdhkarRepository adhkar,
  DateTime date,
) async {
  final categories = await adhkar.categories();
  final sources = [
    for (final seed in const ['virtues', 'salawat'])
      categories.firstWhere((c) => c.seed == seed),
  ];
  final entries = [
    for (final category in sources)
      for (final item in await adhkar.items(category.id))
        (category: category, dhikr: item),
  ];
  return entries[dayNumber(date) % entries.length];
}

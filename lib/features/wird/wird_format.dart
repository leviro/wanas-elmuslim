import '../../core/dates.dart';
import '../../data/user_store.dart';

const List<String> _arabicMonths = <String>[
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

/// Parses an integer entered in Western (`0-9`) or Arabic-Indic (`٠-٩`) digits.
int? parseWirdInt(String raw) {
  final String ascii = raw.trim().replaceAllMapped(
    RegExp(r'[\u0660-\u0669\u06F0-\u06F9]'),
    (Match m) {
      final int code = m[0]!.codeUnitAt(0);
      final int digit = code >= 0x06F0 ? code - 0x06F0 : code - 0x0660;
      return digit.toString();
    },
  );
  if (ascii.isEmpty) return null;
  return int.tryParse(ascii);
}

/// Compact progress for cards, e.g. `٣ / ١٠ صفحة` or `٠ / ١٠٠`.
String formatWirdCompactProgress(Wird wird) {
  final String unit = wird.unit.isEmpty ? '' : ' ${wird.unit}';
  final int? target = wird.target;
  if (target == null) return '${arabicDigits(wird.done)}$unit';
  return '${arabicDigits(wird.done)} / ${arabicDigits(target)}$unit';
}

/// Readable progress for the detail screen, e.g. `٣ من ١٠ صفحة`.
String formatWirdProgress(Wird wird) {
  final String unit = wird.unit.isEmpty ? '' : ' ${wird.unit}';
  final int? target = wird.target;
  if (target == null) return '${arabicDigits(wird.done)}$unit';
  return '${arabicDigits(wird.done)} من ${arabicDigits(target)}$unit';
}

/// Formats a count with an optional unit, e.g. `٥ صفحة`.
String formatWirdCount(int count, String unit) =>
    unit.isEmpty ? arabicDigits(count) : '${arabicDigits(count)} $unit';

/// Heading for the 8-period history section.
String formatWirdHistoryTitle(WirdPeriod period) => switch (period) {
  WirdPeriod.day => 'آخر ${arabicDigits(8)} أيام',
  WirdPeriod.week => 'آخر ${arabicDigits(8)} أسابيع',
  WirdPeriod.month => 'آخر ${arabicDigits(8)} أشهر',
  WirdPeriod.year => 'آخر ${arabicDigits(8)} سنوات',
};

/// Human-readable Arabic date label for one period starting at [start].
String formatWirdPeriodLabel(WirdPeriod period, DateTime start) {
  switch (period) {
    case WirdPeriod.day:
      return '${arabicDigits(start.day)} ${_arabicMonths[start.month - 1]}';
    case WirdPeriod.week:
      final DateTime end = DateTime(start.year, start.month, start.day + 6);
      if (start.month == end.month) {
        return '${arabicDigits(start.day)}–${arabicDigits(end.day)} '
            '${_arabicMonths[start.month - 1]}';
      }
      return '${arabicDigits(start.day)} ${_arabicMonths[start.month - 1]} – '
          '${arabicDigits(end.day)} ${_arabicMonths[end.month - 1]}';
    case WirdPeriod.month:
      return '${_arabicMonths[start.month - 1]} ${arabicDigits(start.year)}';
    case WirdPeriod.year:
      return arabicDigits(start.year);
  }
}

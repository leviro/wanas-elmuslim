import '../../core/dates.dart';

const List<String> _arabicWeekdays = <String>[
  'الإثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

const List<String> kArabicMonths = <String>[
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

/// Formats a local [DateTime] as 12-hour Arabic clock time, e.g. `٥:١٢ ص`.
String formatPrayerTime(DateTime time) {
  final int hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final String minute = time.minute.toString().padLeft(2, '0');
  final String suffix = time.hour < 12 ? 'ص' : 'م';
  return '${arabicDigits(hour12)}:${arabicDigits(minute)} $suffix';
}

/// Compact 12-hour time without period suffix, e.g. `٥:١٢`, for dense rows.
String formatCompactPrayerTime(DateTime time) {
  final int hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final String minute = time.minute.toString().padLeft(2, '0');
  return '${arabicDigits(hour12)}:${arabicDigits(minute)}';
}

/// Formats a remaining [Duration] as `HH:MM:SS` in Arabic-Indic digits.
String formatCountdown(Duration duration) {
  final Duration clamped = duration.isNegative ? Duration.zero : duration;
  final String hours = clamped.inHours.toString().padLeft(2, '0');
  final String minutes = (clamped.inMinutes % 60).toString().padLeft(2, '0');
  final String seconds = (clamped.inSeconds % 60).toString().padLeft(2, '0');
  return '${arabicDigits(hours)}:${arabicDigits(minutes)}:${arabicDigits(seconds)}';
}

/// Formats a local calendar date in Arabic, e.g. `الجمعة، ٢٥ ديسمبر ٢٠٢٦`.
String formatArabicDate(DateTime date) {
  final String weekday = _arabicWeekdays[date.weekday - 1];
  final String month = kArabicMonths[date.month - 1];
  return '$weekday، ${arabicDigits(date.day)} $month ${arabicDigits(date.year)}';
}

/// True when [a] and [b] fall on the same local calendar day.
bool isSameLocalDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Parses an integer entered in Western (`0-9`) or Arabic-Indic (`٠-٩`) digits.
int? parseArabicInt(String raw) {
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

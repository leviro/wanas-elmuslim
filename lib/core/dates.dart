/// Local calendar key (`YYYY-MM-DD`) used to group daily activity.
String formatLocalDay(DateTime date) {
  final y = date.year.toString().padLeft(4, '0');
  final m = date.month.toString().padLeft(2, '0');
  final d = date.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Calendar days from [from] to [to]. Counted in UTC, so the 23 hour day of a
/// clock change still counts as one.
int calendarDaysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

/// Arabic-Indic digits, as used on the mushaf and across the UI.
String arabicDigits(Object value) => value.toString().replaceAllMapped(
  RegExp('[0-9]'),
  (m) => String.fromCharCode(0x0660 + int.parse(m[0]!)),
);

/// How often a wird goal starts again.
enum WirdPeriod {
  day('يومي', 'اليوم'),
  week('أسبوعي', 'هذا الأسبوع'),
  month('شهري', 'هذا الشهر'),
  year('سنوي', 'هذه السنة');

  const WirdPeriod(this.arabicName, this.currentName);

  final String arabicName;

  /// How the running period is called.
  final String currentName;

  /// First day of the period holding [date]. Weeks start on Saturday.
  DateTime start(DateTime date) => switch (this) {
    day => DateTime(date.year, date.month, date.day),
    week => DateTime(
      date.year,
      date.month,
      date.day - (date.weekday - DateTime.saturday) % 7,
    ),
    month => DateTime(date.year, date.month),
    year => DateTime(date.year),
  };

  /// First day of the period before the one starting at [start].
  DateTime previous(DateTime start) => switch (this) {
    day => DateTime(start.year, start.month, start.day - 1),
    week => DateTime(start.year, start.month, start.day - 7),
    month => DateTime(start.year, start.month - 1),
    year => DateTime(start.year - 1),
  };
}

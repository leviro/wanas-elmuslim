/// The five prayers plus sunrise, which ends the Fajr window.
enum PrayerKind {
  fajr('الفجر'),
  sunrise('الشروق'),
  dhuhr('الظهر'),
  asr('العصر'),
  maghrib('المغرب'),
  isha('العشاء');

  const PrayerKind(this.arabicName);

  final String arabicName;
}

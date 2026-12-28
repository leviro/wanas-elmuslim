/// What the sebha counts. Each phrase has its own row per day in `dhikr_counts`.
library;

/// The free count keeps the id the sebha has used from the start.
const String kTasbihDhikrId = 'tasbih';

enum TasbihPhrase {
  free('تسبيح حر'),
  subhanAllah('سبحان الله'),
  alhamdulillah('الحمد لله'),
  allahuAkbar('الله أكبر'),
  tahlil('لا إله إلا الله'),
  istighfar('أستغفر الله'),
  salat('اللهم صلِّ على نبينا محمد');

  const TasbihPhrase(this.label);

  final String label;

  String get id => this == free ? kTasbihDhikrId : '$kTasbihDhikrId:$name';
}

/// Everything counted on the sebha in [counts], whatever the phrase.
int tasbihTotal(Map<String, int> counts) =>
    TasbihPhrase.values.fold(0, (sum, p) => sum + (counts[p.id] ?? 0));

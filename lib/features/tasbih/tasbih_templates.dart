/// Ready-made sets to count in order.
library;

import '../../data/tasbih.dart';

class TasbihTemplate {
  const TasbihTemplate(this.name, this.steps);

  final String name;

  /// Each phrase with how many times it is said, in order.
  final List<(TasbihPhrase, int)> steps;
}

const List<TasbihTemplate> kTasbihTemplates = [
  TasbihTemplate('تسبيح بعد الصلاة', [
    (TasbihPhrase.subhanAllah, 33),
    (TasbihPhrase.alhamdulillah, 33),
    (TasbihPhrase.allahuAkbar, 34),
  ]),
  TasbihTemplate('الاستغفار مائة', [(TasbihPhrase.istighfar, 100)]),
  TasbihTemplate('الصلاة على النبي مائة', [(TasbihPhrase.salat, 100)]),
  TasbihTemplate('التهليل مائة', [(TasbihPhrase.tahlil, 100)]),
  TasbihTemplate('الباقيات الصالحات', [
    (TasbihPhrase.subhanAllah, 25),
    (TasbihPhrase.alhamdulillah, 25),
    (TasbihPhrase.tahlil, 25),
    (TasbihPhrase.allahuAkbar, 25),
  ]),
  TasbihTemplate('الاستغفار ألفًا', [(TasbihPhrase.istighfar, 1000)]),
];

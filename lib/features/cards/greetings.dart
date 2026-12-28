import 'card_art.dart';

class Greeting {
  const Greeting(this.name, this.art, this.title, this.wish);

  /// Shared by all designs for the same occasion.
  final String name;
  final CardArt art;
  final String title;
  final String wish;
}

/// The ready picture of [greeting] as it first appears, made by
/// tools/cards/build.py.
String thumbnailOf(Greeting greeting) =>
    'assets/cards/${'${kGreetings.indexOf(greeting)}'.padLeft(2, '0')}.webp';

const kGreetings = [
  Greeting(
    'رمضان',
    Mihrab.ramadan,
    'رمضان كريم',
    'تقبّل الله منّا ومنكم الصيام والقيام وصالح الأعمال',
  ),
  Greeting(
    'رمضان',
    Mashrabiya.ramadan,
    'أهلًا رمضان',
    'أعاده الله عليكم بالخير واليُمن والبركات',
  ),
  Greeting(
    'رمضان',
    PaperCut.ramadan,
    'مبارك عليكم الشهر',
    'رزقكم الله فيه السكينة والقبول وبلّغكم ليلة القدر',
  ),
  Greeting(
    'عيد الفطر',
    Girih.fitr,
    'عيد فطر مبارك',
    'تقبّل الله طاعاتكم وأدام أفراحكم،\nوكل عام وأنتم بخير',
  ),
  Greeting(
    'عيد الفطر',
    PaperCut.fitr,
    'كل سنة وأنتم طيبون',
    'عيدكم سعيد وبيوتكم عامرة بالفرحة والبركة',
  ),
  Greeting(
    'عيد الأضحى',
    Mihrab.adha,
    'عيد أضحى مبارك',
    'تقبّل الله منّا ومنكم وجعل أيامكم سعادة وبركة',
  ),
  Greeting(
    'عيد الأضحى',
    GoldFoil.adha,
    'عيدكم مبارك',
    'كل عام وأنتم إلى الله أقرب وبألف خير وسلام',
  ),
  Greeting(
    'الجمعة',
    Mashrabiya.friday,
    'جمعة مباركة',
    'اللهم صلِّ وسلّم وبارك على نبينا محمد',
  ),
  Greeting(
    'الجمعة',
    Editorial.friday,
    'طابت جمعتكم',
    'جمع الله لكم فيها خير الدنيا والآخرة واستجاب دعاءكم',
  ),
  Greeting(
    'الحج',
    GoldFoil.hajj,
    'حجّ مبرور',
    'وسعيٌ مشكور وذنبٌ مغفور وعودةٌ حميدة بإذن الله',
  ),
  Greeting(
    'الحج',
    Mihrab.hajj,
    'تقبّل الله حجّكم',
    'كتب الله لكم الأجر العظيم وردّكم سالمين غانمين',
  ),
  Greeting(
    'العودة من العمرة',
    Girih.umrah,
    'عمرة مقبولة',
    'تقبّل الله سعيكم وغفر ذنبكم،\nوحمدًا لله على سلامتكم',
  ),
  Greeting(
    'المولود',
    PaperCut.newborn,
    'مبارك المولود',
    'بارك الله لكم في الموهوب، وشكرتم الواهب، ورُزقتم برّه',
  ),
  Greeting(
    'المولود',
    Editorial.newborn,
    'ألف مبروك المولود',
    'جعله الله من الصالحين وبارك في عمره وأقرّ به أعينكم',
  ),
  Greeting(
    'الزواج',
    GoldFoil.wedding,
    'بارك الله لكما',
    'وبارك عليكما وجمع بينكما في خير ومودّة ورحمة',
  ),
  Greeting(
    'الزواج',
    Girih.wedding,
    'ألف مبروك الزواج',
    'أتمّ الله فرحتكما وملأ بيتكما بالسعادة والبركة',
  ),
  Greeting(
    'النجاح والتخرّج',
    GoldFoil.success,
    'ألف مبروك النجاح',
    'زادك الله علمًا وتوفيقًا، ومن نجاح إلى نجاح أكبر',
  ),
  Greeting(
    'النجاح والتخرّج',
    Editorial.graduation,
    'مبارك التخرّج',
    'نفع الله بك وبعلمك وفتح لك أبواب الخير والتوفيق',
  ),
  Greeting(
    'الشفاء',
    Mashrabiya.recovery,
    'الحمد لله على السلامة',
    'لا بأس، طَهورٌ إن شاء الله،\nألبسك الله ثوب الصحة والعافية',
  ),
  Greeting(
    'السنة الهجرية',
    Mihrab.newYear,
    'عام هجري سعيد',
    'جعله الله عام خيرٍ وبركةٍ وطمأنينةٍ عليكم وعلى أحبابكم',
  ),
];

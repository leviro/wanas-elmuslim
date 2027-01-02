import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class Licenses {
  static void registerLicenses() {
    LicenseRegistry.addLicense(() async* {
      yield LicenseEntryWithLineBreaks([
        'Content and data sources',
      ], await rootBundle.loadString('THIRD_PARTY_NOTICES.md'));
      yield LicenseEntryWithLineBreaks([
        'Amiri Quran',
      ], await rootBundle.loadString('assets/fonts/OFL-AmiriQuran.txt'));
      yield LicenseEntryWithLineBreaks([
        'KFGQPC HAFS Uthmanic Script',
      ], await rootBundle.loadString('assets/fonts/LICENSE-KfgqpcHafs.txt'));
      yield LicenseEntryWithLineBreaks([
        'IBM Plex Sans Arabic',
      ], await rootBundle.loadString('assets/fonts/OFL-IBMPlexSansArabic.txt'));
      yield const LicenseEntryWithLineBreaks(
        ['GeoNames'],
        'Place names are from GeoNames (https://www.geonames.org/), licensed '
        'under Creative Commons Attribution 4.0 '
        '(https://creativecommons.org/licenses/by/4.0/).',
      );
    });
  }
}

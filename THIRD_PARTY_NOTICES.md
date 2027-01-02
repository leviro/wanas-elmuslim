# Third-party notices

The license of this repository covers only the original code. The
material below keeps its own terms.

## Madani page images: King Fahd Complex

- Source: <https://qurancomplex.gov.sa/mushaf-printing>, «مصحف المدينة النبوية
  لأعمال الطباعة», 1441 AH.
- Its usage rights allow free use in software, websites and print.
- The images are not in this repository; `tools/pages/build_pages.py` makes them.

## Quran text and font: King Fahd Glorious Quran Printing Complex

- The ayat the app shows are the Hafs Unicode data v3.0 from the
  [Quran developer platform](https://qurancomplex.gov.sa/quran-developer-platform),
  unchanged. The ayah numbers and quarter signs are placed by the page layout.
- Font: KFGQPC HAFS Uthmanic Script v3.0, free to use and distribute, not to be
  sold or modified. Full text:
  [`assets/fonts/LICENSE-KfgqpcHafs.txt`](assets/fonts/LICENSE-KfgqpcHafs.txt).

## Quran text: Tanzil Project

- Source: <https://tanzil.net/download/>, Uthmani 1.1 and Simple Clean.
- License: Creative Commons Attribution 3.0 and the
  [Tanzil terms](https://tanzil.net/docs/Text_License). Verbatim copies only,
  with the source credited and linked. Copyright (C) 2007-2026 Tanzil Project.
  Updates: <https://tanzil.net/updates/>.
- Files: `content/sources/quran-uthmani-tanzil-v1.1.txt`,
  `content/sources/quran-simple-clean-tanzil.txt`,
  `content/sources/quran-data-tanzil-metadata-v1.0.xml`.

## Tajweed annotations: cpfair/quran-tajweed

- Source: <https://github.com/cpfair/quran-tajweed>.
- License: [Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/).
- Files: `content/sources/tajweed/`, including the Tanzil text copy it was made
  from. The app groups the annotations by colour and maps their offsets to
  the current Tanzil Uthmani text.

## Line layout: quran-qcf4

- Source: <https://github.com/MohamadHajjRabee/quran-qcf4>, version 1.1.0. Only
  the line boundaries are kept.
MIT License

Copyright (c) 2026 Mohamad Hajj Rabee

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.

## Amiri Quran font

- Copyright 2010-2022 The Amiri Quran Project Authors. SIL Open Font License 1.1.
- Full text: [`assets/fonts/OFL-AmiriQuran.txt`](assets/fonts/OFL-AmiriQuran.txt).

## Adhkar: rn0x/Adhkar-json

- Source: <https://github.com/rn0x/Adhkar-json>, which names *Hisnul Muslim* by
  Sa'id al-Qahtani as its origin.
- Permission, from the README section «الترخيص»:
  «هذه الملفات بدون رخصة استخدام، يحق لك فعل ما تريد بها مجانا وبدون أي مسائلة
  قانونية».

## IBM Plex Sans Arabic

- Copyright IBM Corp. SIL Open Font License 1.1.
- Full text: [`assets/fonts/OFL-IBMPlexSansArabic.txt`](assets/fonts/OFL-IBMPlexSansArabic.txt).

## Place names: GeoNames

- Source: <https://download.geonames.org/export/dump/>, retrieved 2026-12-26.
- License: [Creative Commons Attribution 4.0](https://creativecommons.org/licenses/by/4.0/).
- File: `assets/places/places.tsv.gz`, built by `tools/content/build_places.py`.

## Quran recitations: MP3Quran

- Reciters: محمد صديق المنشاوي، ناصر القطامي، ياسر الدوسري، ماهر المعيقلي
  (Hafs, murattal), with MP3Quran's ayah timings.
- Source: <https://www.mp3quran.net>. Its [rights page](https://www.mp3quran.net/ar/privacy/)
  allows any visitor or developer to use any material or link on the site.
- Not bundled in the app: downloaded on the user's choice from the project's
  storage.

## Dart and Flutter packages

Direct runtime dependencies are `flutter`, `material_ui`, `crypto`, `sqflite`,
`path_provider`, `just_audio` (MIT), `adhan_dart` (MIT), `geolocator` (MIT) and `hijri` (BSD 2-Clause). Exact versions are in `pubspec.lock`.
Their licenses are shown in the app under Settings.

## Adhan recording

- [Beautiful adhan.ogg](https://commons.wikimedia.org/wiki/File:Beautiful_adhan.ogg)
  by Adam-synagda, Wikimedia Commons. CC0 1.0 Universal (public domain).

## Ahadith on praying in congregation

- [صحيح البخاري، كتاب الجماعة والإمامة](https://ar.wikisource.org/w/index.php?oldid=484866),
  Arabic Wikisource contributors.
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
  Five reports are copied without their chains of narration.

## Tafsir

- [التفسير الميسر](https://quranenc.com/ar/browse/arabic_moyassar), King Fahd Complex for the
  Printing of the Holy Quran, from the Noble Quran Encyclopedia (QuranEnc.com), version V1.0.1.
  Republished unchanged under QuranEnc's terms: credit the publisher and QuranEnc.com, state the
  version, change nothing, and show no unsuitable advertisements.

## The Forty of al-Nawawi and the ahadith on purification

- [موسوعة الأحاديث النبوية](https://hadeethenc.com/ar/home) (HadeethEnc.com), version 2 of each
  entry: the 42 hadiths and fourteen on purification, with their explanations and lessons,
  unchanged, under HadeethEnc's terms:
  credit the publisher and HadeethEnc.com, state the version, change nothing, and show no
  unsuitable advertisements.

## Names of Allah

- [أسماء الله الحسنى](https://ar.wikipedia.org/w/index.php?oldid=76008909), Arabic Wikipedia
  contributors. [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The names of
  al-Tirmidhi 3507 with the article's meanings; the article's added name is left out.

## Ahadith on dhikr

- [صحيح البخاري، كتاب الدعوات](https://ar.wikisource.org/w/index.php?oldid=305391) and
  [صحيح مسلم، كتاب الذكر والدعاء والتوبة والاستغفار](https://ar.wikisource.org/w/index.php?oldid=20567),
  Arabic Wikisource contributors.
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
  Eleven reports from each are copied without their chains of narration.

## Adhan and dhikr by Sheikh Hossam Hassanein

Official builds play the adhan, the iqama and the dhikr phrases in the voice of Sheikh Hossam Hassanein
(الشيخ حسام حسنين). © 2026 Sheikh Hossam Hassanein, all rights reserved. The
recordings may only be played inside Wanas AlMuslim: copying, sharing or using
them elsewhere is not allowed without his written permission.

## Adhan recordings by Ahmed Khalaf

- [Developer_Athan-1, Developer_Athan-2 and Developer_Athan-3_Fajr](https://github.com/nandxorandor/Athan/tree/ad2bf1799add51cca4aaf1f123b1c212378c7786/app/src/main/assets/athan)
  by Ahmed Khalaf (nandxorandor), who recorded them.
  [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Changed: brought to
  about -14 LUFS and carried as adhan_khalaf_1, adhan_khalaf_2 and adhan_khalaf_fajr.

## Adhan at the Prophet's Mosque

- [Call to prayer from the Prophet's Mosque](https://commons.wikimedia.org/wiki/File:33937_ejaz215_call-to-prayer-from-the-prophet-s-mo.ogg)
  recorded by ejaz215, first published on Freesound.
  [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). Changed: mono, the
  leading silence cut, brought to about -14 LUFS.

## Iqama recording

- [Iqama during Ramadan.wav](https://commons.wikimedia.org/wiki/File:Iqama_during_Ramadan.wav)
  by daSupremo, Wikimedia Commons.
  [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/).
  Converted to Ogg Vorbis, raised by 13 dB and peak limited; the changed file, and its
  CAF copy for iOS, are under the same licence.

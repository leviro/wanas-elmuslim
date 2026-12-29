<p align="center">
  <img src="docs/images/hero.webp" alt="ونس المسلم · Wanas AlMuslim: رفيقك اليومي للقرآن والأذكار والصلاة" width="100%">
</p>

<p align="center">
  <a href="https://github.com/leviro/wanas-elmuslim/actions/workflows/ci.yml"><img src="https://github.com/leviro/wanas-elmuslim/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <a href="https://github.com/leviro/wanas-elmuslim/actions/workflows/codeql.yml"><img src="https://github.com/leviro/wanas-elmuslim/actions/workflows/codeql.yml/badge.svg" alt="CodeQL"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache--2.0%20%2B%20Commons%20Clause-14213F" alt="Apache 2.0 with the Commons Clause"></a>
</p>

Wanas AlMuslim (ونس المسلم) is a companion for the Muslim's day: the Quran,
the adhkar and the prayers, with a gentle follow-up when one is missed. It is a
Flutter app in Arabic for Android, with an iOS project. It works offline, except
the nearby mosques list and reporting a mistake, with no account, no ads and no
tracking.

<table>
  <tr>
    <td align="center"><img src="docs/images/home.webp" alt="الرئيسية" width="260"><br><b>الرئيسية</b></td>
    <td align="center"><img src="docs/images/mushaf.webp" alt="المصحف الرسمي" width="260"><br><b>المصحف الرسمي</b></td>
    <td align="center"><img src="docs/images/tajweed.webp" alt="التجويد الملوّن" width="260"><br><b>التجويد الملوّن</b></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/images/adhkar.webp" alt="الأذكار" width="260"><br><b>الأذكار</b></td>
    <td align="center"><img src="docs/images/follow-up.webp" alt="هل صليت؟" width="260"><br><b>هل صليت؟</b></td>
    <td align="center"><img src="docs/images/prayer.webp" alt="مواقيت الصلاة" width="260"><br><b>مواقيت الصلاة</b></td>
  </tr>
</table>

<sub>Rendered from the app's own widgets with sample data
(<code>python3 tools/readme/build.py</code>).</sub>

## Features

| Area | What it does |
| --- | --- |
| Quran | The King Fahd Complex's official 604 pages, a tajweed mushaf on the same 15 lines, and a verse list. Long press an ayah to highlight it and read its tafsir (التفسير الميسر), bookmark, copy, or share it as text or pictures, with its tafsir if you like. Search, surah and juz index, resume. |
| Prayer times | Calculated on the device for GPS or a chosen city, with 13 calculation methods and Hanafi or Shafi Asr, and a list of the coming days with both dates. [How it works](docs/prayer-times.md). |
| Qibla | A compass dial with degrees, turning live to the Kaaba from the prayer place, with the distance. |
| Mosques | Nearest mosques from Google Places, each opening in Google Maps. Without a key, the button opens the maps app. |
| Hijri calendar | Umm al-Qura month view with occasions and a ±2 day adjustment. |
| Daily | An ayah and a dhikr of the day, and a weekly challenge. |
| Names of Allah | The ninety-nine names with their meanings, and which ones you have learnt. |
| The Forty | Al-Nawawi's Forty with explanations, memorising them in four steps with spaced review, and one hadith at a time on the daily list. |
| Fasting | The days to fast, a record of yours, and reminders the evening before. |
| Greeting cards | Twenty cards in six styles for feasts and family news, with your own line and names, sent as pictures. Without the app's signature is a paid option on Google Play. |
| Purification | Washing and its sunnah for everyone, then a part for men or for women from HadeethEnc. Women also keep their days of excuse, with a private reminder before the end and the prayers due when it ends. |
| Profile | Name, date of birth and gender, all optional, kept on the phone and never sent anywhere by the app. |
| Adhkar | 133 sets, morning and evening apart. A focus reader with a counter that moves on by itself, a list view with a counter beside each dhikr, your own order, daily progress and favourites. |
| Prayer follow-up | A while after the adhan it asks whether you prayed, records the mosque, answers what held you back with a practical step, and shows ahadith on praying in congregation. |
| Floating dhikr | Off until you turn it on. A short dhikr over other apps, at a random minute or a fixed interval, for 5 to 30 seconds, with your own phrases and sounds. |
| Links | Addresses on wanas-elmuslim.com open a surah, ayah, page, adhkar section or the calendar. [How they work](docs/links.md). |
| Tasbih | Seven phrases counted apart, targets or ready-made sets, a clock and countdown, monthly totals, a mute switch, and a guided session that says the dhikr in the phone's Arabic voice. Ahadith on the worth of dhikr. |
| Home | The next prayer under a sky that follows the clock, every section one tap away, the adhkar for this hour, resume reading, today's tasks, your wird. |
| Daily tasks | The five prayers and the morning and evening adhkar are on the list every day, with a streak for keeping them. Add other adhkar, a Quran or tasbih goal, and tasks of your own, religious or not. 30 days of history. |
| Adhan | Before the prayer, the adhan and the iqama, each as a full window or a notification, with your own sound if you like. The volume keys can stop it. The Fajr adhan can ask one, three or five sums before it stops, and rings again after 5, 10 and 15 minutes if nobody answers. Official builds use the adhan of Sheikh Hossam Hassanein. Times can be moved by the minute. |
| Reminders | Adhkar and your own reminders, as ordinary notifications or through the system alarm clock. A notification centre lists them. |
| Widgets | Today's prayer times, the next prayer, a 4x1 strip with the next adhan and its iqama, today's tasks (tick them there), and quick access. Launcher shortcuts on the app icon. |
| Wird | Goals per day, week, month or year, with a progress screen and history. |
| Recitations | Four reciters. Download one ayah, a surah, a page, a juz or the whole Quran, then listen offline while the mushaf follows. |
| Journey | A private 14-day view of pages read, dhikr repetitions and wird. No rankings. |
| Privacy | Local storage only. Export or delete everything from Settings. |

Not included yet: translations. The iOS project
compiles and has not been run on a device yet.

## Content

Report a mistake with the note button on an ayah, a dhikr or a hadith.

Quran text comes unchanged from Tanzil, and the printed pages come from the
King Fahd Complex. Sources and licenses are listed in
[docs/licenses.md](docs/licenses.md).

## Build and test

Requirements: Flutter 3.50.3 (stable), Python 3.12 or newer, and an Android SDK
for APK builds.

```bash
flutter pub get
```

```bash
flutter test
```

```bash
python3 -m unittest discover -s tools/content
```

To include the official mushaf pages, build them first (needs the official zip,
see [docs/content.md](docs/content.md)):

```bash
python3 tools/pages/build_pages.py
```

```bash
flutter build apk --release --split-per-abi
```

Without an upload key a release is signed with the debug key, which is only
good for trying it. Publishing: [docs/releasing.md](docs/releasing.md).

## Layout

```
lib/
  app/        shell, shared services, shared dialogs
  data/       content and user repositories, prayer times
  features/   one folder per screen area
  theme/      colours, type, tajweed and prayer-period styles
assets/       bundled content database and fonts
content/      pinned source files and their manifests
tools/        content pipeline, icon, audio sealing and README pictures
docs/         architecture, content and decision records
```

Read [docs/architecture.md](docs/architecture.md) before changing the data
layer, and [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## License

The source code is available under [the Wanas AlMuslim License](LICENSE): Apache
2.0 with the Commons Clause and a no-paid-features condition. You may use, change
and share it, and your version need not be open. You may not sell it, run it as a
paid service, or charge for any feature or content in it. The official app sells
one option through Google Play: greeting cards without its signature. Versions 0.1.0 and
earlier remain under Apache 2.0 alone. Because selling is excluded, this is not
an "open source" licence in the OSI sense. The license
does **not** cover the Quran text, adhkar data, fonts or recordings. Each keeps
its own terms, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). The
recordings of Sheikh Hossam Hassanein are
[for this app only](docs/adhan-recording-license.md) and are not in the
repository. Security reports: [SECURITY.md](SECURITY.md).

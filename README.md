<p align="center">
  <img src="docs/images/logo.png" alt="ونس المسلم" width="200">
</p>

<h1 align="center">ونس المسلم · Wanas AlMuslim</h1>

<p align="center">
رفيق يومي خاص للقرآن والأذكار ومواقيت الصلاة، يعمل بالكامل بدون إنترنت.
</p>

<p align="center">
  <img src="docs/images/mushaf.png" alt="Official Madani mushaf page" width="240">
  <img src="docs/images/tajweed.png" alt="Tajweed mushaf page" width="240">
  <img src="docs/images/today.png" alt="Home screen" width="240">
  <img src="docs/images/adhkar.png" alt="Adhkar screen" width="240">
</p>

Wanas AlMuslim is a private, offline companion for Quran reading, adhkar and
prayer times. It is an Android-first Flutter app in Arabic, with no account, no
server, no ads and no tracking.

## Features

| Area | What it does |
| --- | --- |
| Quran | The King Fahd Complex's official 604 pages, a tajweed mushaf on the same 15 lines, and a verse list. Long press an ayah to highlight it and bookmark, copy, share or note it. Search, surah and juz index, resume. |
| Prayer times | Calculated on the device for GPS or a chosen city, with 13 calculation methods and Hanafi or Shafi Asr. [How it works](docs/prayer-times.md). |
| Hijri calendar | Umm al-Qura month view with occasions and a ±2 day adjustment. |
| Adhkar | 132 categories. A focus reader with a counter that moves on by itself, a list view, daily progress and favourites. |
| Tasbih | A tap counter with targets of 33, 99, 100 or none. |
| Home | Next prayer with countdown, every section one tap away, the adhkar for this hour, resume reading, today's tasks, your wird. |
| Daily tasks | Choose adhkar, prayers, a Quran goal, a tasbih goal and your own tasks. A 30 day history, without streaks or points. |
| Adhan | Before the prayer, the adhan and the iqama, each as a window with a stop button or a notification, with your own sound if you like. Times can be moved by the minute. |
| Reminders | Adhkar and your own reminders, as ordinary notifications or through the system alarm clock. A notification centre lists them. |
| Widgets | Today's prayer times, the next prayer, today's tasks (tick them there), and quick access. Launcher shortcuts on the app icon. |
| Wird | Goals per day, week, month or year, with a progress screen and history. |
| Journey | A private 14-day view of pages read, dhikr repetitions and wird. No streaks, points or rankings. |
| Privacy | Local storage only. Export or delete everything from Settings. |

Not included yet: recitation audio, translations, tafsir. An iOS project is in
`ios/` and has not been built or tested yet.

## Content status

The Quran and adhkar are **provisionally approved by the project owner** pending
review inside the app. No scholar has reviewed them. Please report any mistake
with the note button on the ayah or dhikr.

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

Release builds are currently signed with the debug key. They are for local
testing only.

## Layout

```
lib/
  app/        shell, shared services, shared dialogs
  data/       content and user repositories, prayer times
  features/   one folder per screen area
  theme/      colours, type, tajweed and prayer-period styles
assets/       bundled content database and fonts
content/      pinned source files and their manifests
tools/        content pipeline and icon builder
docs/         architecture, content and decision records
```

Read [docs/architecture.md](docs/architecture.md) before changing the data
layer, and [CONTRIBUTING.md](CONTRIBUTING.md) before opening a pull request.

## License

The original source code is under the [Apache License 2.0](LICENSE). The license
does **not** cover the Quran text, adhkar data or fonts. Each keeps its own
terms, listed in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md). Some of those
terms must be settled before any public release.

# Changelog

## Unreleased

## 0.4.1 (2027-01-02)

### Changed

- One switch turns iqama on, with minutes for each prayer: Fajr 25, Dhuhr 15,
  Asr 15, Maghrib 10, Isha 15.
- Buttons change each prayer's iqama by one or five minutes.

## 0.4.0 (2027-01-02)

### Added

- The mushaf in the King Fahd Complex's Hafs text and font.
- Continuous vertical scrolling in the mushaf.
- Volume keys turn mushaf pages, and up to three page markers.
- A general adhan voice and volume, with a choice for each prayer.
- A general iqama sound and time after the adhan, with a choice for each prayer.
- General switches to ring in silent and Do Not Disturb, for the adhan and iqama.
- The prayer times in a permanent notification.
- The ayah and dhikr of the day in the daily tasks.
- Ready-made suggestions for a new wird.

### Changed

- The day starts at Fajr.
- Home shows the wird, adhkar, tasbih and qibla up front.
- Achievements have levels.
- The highlighted ayah is blue and covers the full line.

### Fixed

- The dhikr of the day can be marked as done.
- A database from a newer version of the app is left as it is.

## 0.3.1 (2027-01-01)

### Changed

- The prayer follow-up shows a prayer once its time has come.

### Fixed

- A prayer can no longer be marked as prayed before its time.
- The prayer widgets no longer stay without the city, time and countdown.
- The home card shows the new day's ayah and dhikr after midnight.
- A new task or reminder no longer starts with a deleted one's ticks and history.
- The day of a hadith's next review and the age limit of a follow-up link are
  right across a clock change.
- Dhikr and tasbih counters work on phones with an older SQLite, such as some on
  Android 10.
- The volume buttons stop the adhan when it shows as a notification only.
- A screen whose data fails to load says so, and no longer keeps spinning. The
  tafsir offers to try again.
- A reminder whose data fails to load no longer loses the wirds linked to it.
- Web links also open the APK from GitHub.

## 0.3.0 (2026-12-29)

### Added

- Five main tabs: home, Quran, worship, library and more.
- A floating tab bar with a sliding pill, and a short transition between tabs.
- Recitations by four reciters from MP3Quran: download an ayah, a surah, a page,
  a juz or the whole Quran, and listen while the mushaf follows.
- A switch for each prayer alert: whether it sounds under Do Not Disturb.
  During a call an alert is a notification only.

### Changed

- The main screens are redesigned around the tabs.
- The Quran screen's header is short, so the list of surahs is in sight.

### Fixed

- The APK on GitHub installs on phones without Google services. It is signed
  apart from Google Play, so remove an earlier one once before installing it.

## 0.2.0 (2026-12-28)

### Added

- Qibla compass with degrees, from the prayer place.
- Nearby mosques from Google Places; without a key, the maps app.
- Prayer times for the coming days beside the Hijri calendar.
- Fajr alarm that asks one, three or five sums before it stops.
- Fasting days, with a reminder the evening before and a record.
- The 99 names of Allah, al-Muyassar tafsir, and the Forty of al-Nawawi with a
  memory game.
- Purification rulings for men and women, and an optional profile kept on the
  phone.
- Greeting cards, and sharing an ayah as text or picture. A card without the
  app's signature can be paid for once its Play products exist.
- Sebha phrases, monthly totals, timed counting and guided sessions.
- Daily ayah and dhikr, a weekly challenge, achievements and ahadith on the
  worth of dhikr.
- Floating dhikr on screen, by voice or both, in the voice of Sheikh Hossam
  Hassanein. The voice follows the notification or the media volume.
- The Sheikh's iqama, and more adhan voices under open licences.
- A 4x1 widget with the next prayer and iqama.
- A button to report a mistake in the content. Its server is not live yet.

### Changed

- Adhkar: morning and evening apart, your own order, counts that match the
  text, and Quran quotes drawn as in the mushaf.
- The adhan and iqama fade in over 3 seconds. "Try" buttons play at 60%.
- Permissions have their own page.
- Licence: Apache 2.0 with the Commons Clause.

### Fixed

- Widget countdowns no longer run below zero.
- Follow-up reminders can no longer delay an adhan.

## 0.1.x

The first releases: the Quran, adhkar, prayer times and adhan, "Did you
pray?", daily tasks, the floating reminder and widgets.

# Architecture

## Layers

```
features/  widgets, one folder per area
   |  AppScope.of(context)
data/      QuranRepository, AdhkarRepository   -> content.db (read only)
           UserStore                           -> user.db (read write)
           prayer/                             -> pure calculation
```

There is no state-management package. `UserStore` is a `ChangeNotifier`, and
screens rebuild from it with `ListenableBuilder` and `FutureBuilder`. Rules that
must hold together, such as "count a dhikr and log it", are single transactions
in `UserStore`.

## Startup

1. Read `assets/content/manifest.json`.
2. Copy `content.db` out of the APK when the installed copy is missing or its
   hash differs. The hash is checked before the copy is used.
3. Open `user.db`, upgrading older versions. A damaged file is renamed aside and
   a new one is created. Any other error is shown to the user and nothing is
   deleted.

A failure stops at an error screen with a retry button.

## Reminders

`reminder_plan.dart` is a pure function from the settings to the next 14 days of
notifications. `NotificationService` schedules that plan and sends it again only
when it changes. Each send also writes the plan to the `notification_log` table,
which the notification centre reads: entries whose time has passed are the
history.

The user picks how reminders are scheduled. An ordinary exact alarm can be
stretched into a one hour window by some ROMs (ColorOS does). The alarm clock
mode is left alone by them and shows the alarm icon.

## Prayer alerts

The three alerts of a prayer (before the adhan, the adhan, the iqama) do not go
through the notification plugin. `NotificationService` hands them to
`AdhanBackend`, and `android/.../adhan/` keeps the list and sets one alarm for
the next one. A foreground service plays it: the alarm stream when the alert
rings on a silent phone, the notification stream otherwise. The window is a
native activity, so it opens without starting Flutter. During a call an alert is
a notification only. Sounding on a silent phone and under Do Not Disturb are two
separate choices for each alert: while Do Not Disturb is on only its own choice
counts. It comes up over the lock
screen through a full screen intent, and over other apps only with the overlay
permission. Alarms are set again after a restart, an update or a clock change.
The adhan and the iqama fade in over 3 seconds, and the Fajr challenge over 30.
A try from the settings plays at 60% of its stream, whatever is set.

The defaults: the adhan is on for the five prayers, opens the window and rings
on a silent phone. The other two are quiet notifications until the user changes
them. A sound the user picks is copied into the app.

## Daily tasks

`lib/data/tasks.dart` holds the list the user chose. `dailyChecklist` turns it,
the wirds and the custom reminders into the day's rows, and `doneTasks` also
ticks the goals the app can see for itself (pages read, tasbih count). Ticks are
rows of `checks(day, item)`. The tasks widget reads and writes that same table
from Kotlin, so it works while the app is closed.

The five prayers and the morning and evening adhkar are always on the list
(`withMandatory`). `lib/data/companion.dart` holds the rest of the following up:
man or woman (asked once, stored on the phone), a woman's days of excuse, where
a prayer was prayed and what got in the way (`prayer_answers`), and the streak.
The advice shown is the app's wording. The ahadith come from `content.db`.

"Did you pray?" and the repeating adhkar reminders are planned like the adhan
and set by Android. When one is due, `Nudge.kt` reads `checks` and stays silent
if the task is ticked, whether the tick came from the app or the widget.

## Floating dhikr reminder

`android/.../popup/DhikrPopup.kt` shows a phrase over other apps for 5 to 30
seconds, says it, or both, then sets the next time: the user's interval, or a
random 1 to 15 minutes. Both switches are off until turned on. The window needs
the "display over other apps" permission and never shows on a locked screen,
during a call or during the adhan. The voice is the file the user picked for a
phrase, or else the reciter saying it in builds that carry that recording
(`tools/audio/seal.py`). With the window up it says the same words; alone, any
phrase. The user chooses whether it sounds with the phone open, locked or both,
and whether it follows the notification or the media volume. It is silent on
silent, vibrate and Do Not Disturb, and never plays over music. The alarm wakes
the phone only when the voice is wanted on a locked one.

## Widgets and links

The widgets are native `RemoteViews` in `android/.../widgets/`. The app hands
them 30 days of prayer times as JSON (`lib/app/widget_sync.dart`), so they draw
while it is closed. Widgets, launcher shortcuts and notifications all open
screens through `openLink` in `lib/app/notification_router.dart`.

Web links on `wanas-elmuslim.com` are turned into the same form by
`lib/app/web_link.dart`:

| Address | Opens |
| --- | --- |
| `/quran` | Surah list |
| `/quran/2` | Surah 2 |
| `/quran/2/255` | Ayah 255 of surah 2, highlighted |
| `/quran/page/50` | Mushaf page 50 |
| `/adhkar` | Adhkar sections |
| `/adhkar/morning-evening`, `/adhkar/before-sleep`, `/adhkar/on-waking`, `/adhkar/after-prayer` | That section |
| `/adhkar/27` | Section by its number in the adhkar source |
| `/prayer`, `/tasbih`, `/tasks`, `/calendar` | That screen |

Such an address is untrusted input. Android passes it on only up to 512
characters. The parser accepts `https` on the two hosts, at most three short
lowercase segments and bounded numbers, and never reads the query. Anything else
opens the app and nothing more. Links only open screens; none changes data.

Android opens them in the app without asking once the domain serves
`/.well-known/assetlinks.json` naming the package and the SHA-256 fingerprint of
the release certificate. Until then, test with `adb shell am start -a
android.intent.action.VIEW -d <address> <package>/com.wanas.wanasmuslim.MainActivity`.

ColorOS launchers accept a request to pin a widget and never show it. The app
therefore shows the manual steps, and offers one tap adding elsewhere only.

## iOS

`ios/` holds the iOS app. It compiles in the `iOS build` workflow (first on
2026-12-26) and has not yet been run on a device.

iOS runs none of the app's Android code, so it differs:

- Every reminder, the adhan included, is a local notification. The adhan and
  iqama play clips in `ios/Runner/*.caf`, under the 30 seconds iOS allows, and
  follow the phone's silent switch.
- iOS keeps 64 pending notifications, so follow-ups are planned two days ahead
  and the adhans take the rest (about five days).
- Nothing runs when a notification falls due. A ticked task's follow-ups are
  removed by planning again while the app is open.
- No home screen widgets, floating reminder, adhan window, chosen sounds or
  volume control. Their settings are hidden.

`.github/workflows/ios.yml` compiles it without signing. It runs only when
started by hand.

## Official pages

`lib/data/official_pages.dart` reads the King Fahd Complex page images bundled
in `assets/pages/official/`. A long press maps to an ayah through the medallion
positions in their index.

## Mushaf rendering

The tajweed page is text, drawn with the Amiri Quran font.

- `lines` holds every printed line of the 604 pages: ayah words, surah name or
  basmala.
- The reader picks one font size per page from the widest line, then justifies
  each line. Line and page breaks therefore match the printed mushaf.
- Tajweed colours are offsets into each word. The text itself is never changed.

## Recitations

The CDN (`cdn.wanas-elmuslim.com`, an R2 bucket) holds `recitations/<reciter>/`
with one MP3 per surah, and `recitations/index/<reciter>.json` with the first
and last byte of every ayah. Ayah 1 begins with the file, so it carries the
basmala.

`lib/data/recitations.dart` fetches any choice of ayahs with one range request
per run of neighbours and cuts the answer into one file per ayah as it arrives.
A file takes the ayah's name only when whole, so a stopped download continues
where it was. The files live in the app's private folder, outside backups.

`recitation_bar.dart` plays them with `just_audio` under the mushaf. Downloads
and playback need the app's process: there is no background service yet.

## Selecting an ayah

The reader keeps one selected ayah. On the printed pages `officialPageAyahBoxes`
works out the rows each ayah covers from the medallion positions, since the
image has one equal row per line. The same boxes draw the highlight and decide
which ayah a press belongs to. Pages 1 and 2 are set in a circle and keep the
medallion only.

## Tajweed colours

| Colour | Meaning |
| --- | --- |
| Green | Obligatory and necessary prolongation |
| Blue | Natural prolongation marked with a small alef |
| Pink | Nasalisation: ghunnah, ikhfa, idgham, iqlab |
| Orange | Heavy letters (خ ص ض غ ط ق ظ) and qalqalah |
| Grey | Letters that are not pronounced |

The rules come from the source annotations. The heavy letters are added by the
build tool. The colouring of ر and of the name of Allah is not modelled.

## Prayer times

`lib/data/prayer/` calculates on the device and names a GPS position from a
bundled GeoNames list. The method is explained in
[prayer-times.md](prayer-times.md).

## Hijri dates and wird periods

`lib/core/hijri.dart` converts with the Umm al-Qura tables of the `hijri`
package, plus a user offset of up to two days. A wird goal restarts daily, weekly
(Saturday), monthly or yearly; progress is stored per day and summed per period.

## Search

Ayat are indexed in modern spelling without diacritics, so «العالمين» matches
ٱلْعَـٰلَمِينَ. The index is never displayed.

## Decisions

Decision records are in [adr/](adr/).

# Roadmap

## Needed before Google Play

The code for tips and the rating prompt ships in the app. Both stay inactive
until these are done in Play Console and in the build.

- [ ] Final application id in place of `com.wanas.elmuslim.dev`.
- [ ] An upload keystore. Release builds are signed with debug keys today.
- [ ] A Play Console account with a merchant profile (Egypt is supported).
- [ ] In-app products `tip_1`, `tip_2`, `tip_5`, `tip_10`, `tip_50`,
      `tip_100`, priced US$1 to US$100.
- [ ] A privacy policy page for the store listing.
- [ ] Exact-alarm declaration for the prayer alerts.

Play's payments policy sets two limits:

- Tips go through Play billing. The app must not call them tax-exempt
  donations, which Play billing does not accept.
- Nothing in the app may link to another way of paying. The GitHub link must not
  lead to a payment or sponsor button.

Permissions Google Play reviews, each needing a declaration or a reason:
`SCHEDULE_EXACT_ALARM`, `USE_FULL_SCREEN_INTENT`, `SYSTEM_ALERT_WINDOW` (the
adhan window over other apps) and `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`. If
the last is refused, open the battery settings list instead of asking directly.

## Needed before the App Store

- A Mac, or the manual `iOS build` workflow, to compile it for the first time.
- An Apple Developer account for signing, TestFlight and release.
- A test on an iPhone: permission, adhan sound, location, sharing.
- Tip products in App Store Connect with the same identifiers as Google Play.
- Later: AlarmKit or a critical alerts entitlement so the adhan sounds on a
  silent phone, WidgetKit widgets, and universal links
  (`apple-app-site-association` on the domain).

## Recitation and tafsir

Asked for on 2026-12-26, to be built later.

- The ayah toolbar takes its actions from a list, so "play" and "tafsir" are one
  entry each. `AyahRef` is the key for both.
- Recitation needs audio files per ayah with a licence that allows it, a place
  to download them from, the `INTERNET` permission, and a player that keeps
  going with the screen off.
- Tafsir needs a text with a licence that allows bundling, added to
  `content.db` by `tools/content/`.

## Before the repository goes public

- [ ] Remove the quran.com files from the git history.
- [ ] Protect the self-hosted runner from forks, or move CI to hosted runners.

## Later

- [ ] More widgets: today's tasks, the ayah or dhikr of the day.
- [ ] Check one tap widget adding on a Pixel, a Samsung and a Xiaomi phone.
- [ ] Decide how the official mushaf pages are delivered (about 62 MB).
- [ ] Listen for purchases at app start, so a payment that finishes after the
      support screen closes is completed (Play refunds it after three days).
- [ ] A Fajr adhan recording with «الصلاة خير من النوم».
- [ ] Hadith references for the adhkar.
- [ ] Review of the text, tajweed colouring and adhkar by a qualified person.

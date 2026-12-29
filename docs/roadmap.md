# Roadmap

## Version 0.2.0

Asked for on 2026-12-28. A box is ticked when the work is in the code with a
test.

Offline, no new content:

- [x] Qibla, sebha phrases with monthly totals, weekly challenge, ahadith on
      dhikr.
- [x] Location off or refused: say so and open the settings page.
- [x] Prayer times for the coming days, with Hijri and Gregorian dates.
- [x] Nearby mosques in the app, from Google Places, nearest first. A build without a key opens the maps app.
- [x] Sebha: mute, ready-made counts, a guided session that says the dhikr.
- [x] Ayah of the day and dhikr of the day.
- [x] Share an ayah as an image.
- [x] Greeting cards.
- [x] Fasting days: list, reminder the evening before, record.
- [x] Fajr alarm that asks one, three or five questions before it stops.
- [x] Separate morning and evening adhkar, your own order, counts that match.
- [x] Qibla dial with degrees; ayah shared with its tafsir over pictures.
- [x] The Forty on the daily list; purification for men and women; an optional
      profile.
- [x] Greeting cards without the signature, paid through Google Play.

Needs content with a clear licence:

- [x] The names of Allah.
- [x] A short tafsir (الميسر or another whose licence allows bundling).
- [x] The Forty of al-Nawawi with an explanation, and a memorisation game.

Needs the network or a server (each waits for the owner's yes):

- [x] Recitations on demand from Cloudflare R2.
- [ ] Recitations: keep playing and downloading with the app in the background.
- [x] More adhan recordings under open licences (Ahmed Khalaf, the Prophet's
      Mosque).

Project:

- [x] Licence: free to use and share, nothing paid inside.
- [x] Rules for contributions and for donated voices, with the privacy text.
- [x] How the web links work (`docs/links.md`).
- [x] Libraries up to date.
- [ ] Islamic wallpapers: set aside for now.

## Left after 0.2.0

- [ ] The report server. Until it is live, the app says it cannot send.
- [ ] A Google Places key (`MAPS_API_KEY` secret) for the list inside the app.
- [ ] The two card products in Play Console
      ([paid-signature.md](paid-signature.md)).
- [ ] A general feedback form in the app (asked 2026-12-27).
- [ ] Permission for adhans from TVQuran and the reciters' offices. The Mecca
      recording waits for proof of its uploader's rights.
- [ ] A qualified person reads the tafsir, the Forty, the names and the
      purification texts.
- [ ] Heard and seen on a phone: the try at 60%, the fade, the Fajr alarm at
      night and the compass.
- [ ] The floating voice may come late on a locked phone that delays alarms
      (seen on ColorOS).
- [ ] Play closed test: 12 testers for 14 days.

## Encouragement

The app should draw the person to worship. Game elements stay private and
forgiving:

- Progress shows what was done, never what was missed.
- A streak survives a missed day once a week.
- Tie new habits to the prayers, which already happen every day.
- No leaderboards and no comparing people, which invites showing off.

## Needed before Google Play

The code for tips and the rating prompt ships in the app. Both stay inactive
until these are done in Play Console and in the build.

- [x] The secrets of the Play workflow ([releasing](releasing.md)).
- [ ] A Play Console account with a merchant profile (Egypt is supported).
- [ ] In-app products `tip_1`, `tip_2`, `tip_5`, `tip_10`, `tip_50`,
      `tip_100`, priced US$1 to US$100.
- [x] A privacy policy page for the store listing.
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

## Later

- [ ] More widgets: today's tasks, the ayah or dhikr of the day.
- [ ] Check one tap widget adding on a Pixel, a Samsung and a Xiaomi phone.
- [ ] Listen for purchases at app start, so a payment that finishes after the
      support screen closes is completed (Play refunds it after three days).
- [ ] A Fajr adhan recording with «الصلاة خير من النوم».
- [ ] Hadith references for the adhkar.
- [ ] Review of the text, tajweed colouring and adhkar by a qualified person.

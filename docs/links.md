# Web links into the app

Anyone can share a link to a screen of the app. The website answers the same
addresses, so a link works with or without the app.

## Addresses

All on `https://wanas-elmuslim.com` (and `www.`):

| Address | Opens |
| --- | --- |
| `/quran` | The Quran home |
| `/quran/2` | Surah 2 (1 to 114) |
| `/quran/2/255` | Ayah 255 of surah 2 |
| `/quran/page/255` | Mushaf page 255 (1 to 604) |
| `/adhkar` | The adhkar home |
| `/adhkar/morning-evening` | A section, by number or by name |
| `/prayer` | Prayer times |
| `/tasbih` | The sebha |
| `/tasks` | The task history |
| `/calendar` | The Hijri calendar |

## With and without the app

- **Installed from Google Play.** Android opens the link in the app. It trusts
  the app because `/.well-known/assetlinks.json` names the Play signing
  certificate (`ANDROID_CERT_SHA256` in `site/config.json`).
- **Not installed.** The browser shows a page for that address with what it
  would open, and a button to join the beta (`/join`). Once `PLAY_STORE_URL` is
  set in `site/config.json`, the button leads to Google Play.
- **Typed in the browser.** Android keeps a typed address in the browser. The
  page is shown, as when the app is not installed.
- **Test builds** (`-Pdev=true`) are signed with another key, so links open the
  Play version when both are installed.

Unknown addresses show the site's 404 page, in Arabic or English.

## Rules for changes

The app (`lib/app/web_link.dart`), the worker (`site/worker.js`) and the check
(`site/check.mjs`) hold the same shapes. A new address changes all three, plus a
page in `site/content/app/`. Paths are allow-listed, numbers are bounded, a link
over 512 characters is ignored, and queries are never read.

## Try one on a phone

```bash
adb shell am start -a android.intent.action.VIEW \
  -d https://wanas-elmuslim.com/quran/2/255 com.wanas.elmuslim
```

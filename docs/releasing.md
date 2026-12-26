# Releasing to Google Play

The **Google Play** workflow (`.github/workflows/play.yml`) builds a signed app
bundle and uploads it. It is started by hand, from `main`.

## Set up once

1. **Upload key.** Keep the file and its password safe. Google can reset a lost
   upload key.

   ```bash
   keytool -genkeypair -v -keystore upload.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
   ```

2. **Token for the private assets.** A fine-grained personal access token, owned
   by `leviro`, for `wanas-private-assets` only, with Contents: Read-only.
3. **Service account.** In a Google Cloud project, enable the *Google Play
   Android Developer API*, create a service account and a JSON key. In Play
   Console, under Users and permissions, invite its email and give it release
   permissions for the app.
4. **Secrets**, in the `play` environment:

   ```bash
   base64 -w0 upload.jks | gh secret set UPLOAD_KEYSTORE --env play
   ```

   ```bash
   gh secret set UPLOAD_KEYSTORE_PASSWORD --env play
   ```

   ```bash
   gh secret set ASSETS_TOKEN --env play
   ```

   ```bash
   gh secret set PLAY_SERVICE_ACCOUNT_JSON --env play < service-account.json
   ```

## The first upload

Play's API cannot make an app's first release. Run the workflow with `upload`
off, download the bundle from the run and add it by hand to a testing track. The
repository is public, so anyone signed in to GitHub can download that file for
the one day it is kept.

In Play Console, let Google generate the app signing key, and turn automatic
protection off: it would send people who got the APK elsewhere to Play.

## Every release

Start the workflow and pick the track (`alpha` is closed testing) and the
status. Keep `draft` until the app has been published once. The version name
comes from `pubspec.yaml`; the version code is the run number.

## The APK for direct download

Play Console, Latest releases and bundles, pick the bundle, Downloads, *Signed,
universal APK*. It is signed like the Play install, so one updates the other.

## The private assets

`leviro/wanas-private-assets` holds `audio/` (the reciter's recordings) and
`pages/` (the mushaf page images from `tools/pages/build_pages.py`). Push to it
by hand when a recording or the renderer changes.

## By hand

```bash
UPLOAD_KEYSTORE_FILE=$HOME/upload.jks UPLOAD_KEYSTORE_PASSWORD=... flutter build appbundle --release
```

# Releasing to Google Play

The **Google Play** workflow (`.github/workflows/play.yml`) builds a signed app
bundle and uploads it. A `v*` tag starts it, or a person does by hand. Nothing
else releases.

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

5. **Tags.** In Settings, Environments, `play`, Deployment branches and tags,
   add the tag rule `v*` next to `main`. Without it a tag cannot read the
   secrets.

## The first upload

Play's API cannot make an app's first release. Run the workflow with `upload`
off, download the bundle from the run and add it by hand to a testing track. The
repository is public, so anyone signed in to GitHub can download that file for
the one day it is kept.

In Play Console, let Google generate the app signing key. Automatic protection
may stay on: it only touches what Play delivers, and the APK for direct download
never passes through Play.

## Every release

Add the version to `CHANGELOG.md`. Write what Play shows as new in
`distribution/whatsnew/whatsnew-ar` (at most 500 characters). Then tag the
commit on `main` and push the tag:

```bash
git tag v0.1.1 origin/main
git push origin v0.1.1
```

The workflow uploads to closed testing (`alpha`), creates the GitHub release and
attaches an APK signed with the upload key. The tag is the version name and the run number
is the version code.

Two repository variables change the defaults: `PLAY_TRACK` (`alpha`) and
`PLAY_RELEASE_STATUS` (`completed`). Set the second to `draft` while the app has
never been published, or Play refuses the upload.

Started by hand, the workflow asks for the track and the status. It makes no
GitHub release, and the version name comes from `pubspec.yaml`.

## The APK for direct download

The workflow builds it and signs it with the upload key, so it carries no Play
protection and installs on phones without Google services. What follows from
the second signature:

- It and the Play install cannot update each other. Changing from one to the
  other means exporting the data, removing the app and installing again.
- `ANDROID_CERT_SHA256` in `site/config.json` lists both certificates, comma
  separated, so web links open either copy. The workflow log prints the upload
  certificate's fingerprint.
- The Places key is restricted by package and certificate: add the upload
  certificate's SHA-1 to it, or nearby mosques fail in this copy.
- Tips and the paid signature need the copy from Google Play.
- If Google resets the upload key, keep the old file: copies installed from
  GitHub only update from the same key.

## The private assets

`leviro/wanas-private-assets` holds `audio/` (the reciter's recordings) and
`pages/` (the mushaf page images from `tools/pages/build_pages.py`). Push to it
by hand when a recording or the renderer changes.

## By hand

```bash
UPLOAD_KEYSTORE_FILE=$HOME/upload.jks UPLOAD_KEYSTORE_PASSWORD=... flutter build appbundle --release
```

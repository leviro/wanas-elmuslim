# Contributing

Thank you for helping. This app shows religious text, so a few rules are strict.

## Religious content

- Never type, generate, translate, correct or "clean" Quran, hadith or adhkar
  text. That includes AI tools. Text enters the app only from a pinned source
  file through `tools/content/`.
- Every source has a manifest in `content/manifests/` with its URL, retrieval
  date, SHA-256, license and review state.
- A text mistake is fixed at the source: report it, change the pinned file with
  its manifest hash, and rebuild. Do not edit `assets/content/content.db`.
- The app refuses to show a dataset that is not approved, or a database whose
  hash does not match the manifest. Keep it that way.

## Setup

1. Install Flutter 3.50.3 (stable) and Python 3.12 or newer.
2. Run `flutter pub get`.
3. Run the tests below once before changing anything.

## Before a pull request

```bash
dart format lib test
```

```bash
flutter analyze
```

```bash
flutter test
```

```bash
python3 -m unittest discover -s tools/content
```

If you changed anything under `content/` or `tools/content/`, rebuild and commit
the database and manifest together:

```bash
python3 tools/content/build_content.py
```

## Code guidelines

- Import Material from `package:material_ui/material_ui.dart`.
- Widgets get services from `AppScope`. Database access and multi-step updates
  belong in `lib/data/`.
- Colours come from the theme (`Theme.of`, `AppColors.of`).
- UI strings are Arabic. Displayed numbers go through `arabicDigits`.
- Every screen must fit a 360 x 640 phone at 1.8 text scale.
- No analytics, ads, accounts or network calls. A new dependency needs a reason
  in the pull request.
- No streaks, points, leaderboards or guilt wording.

## Commits and pull requests

- One change per pull request, with a short imperative title such as
  `quran: keep the page when switching view`.
- Describe what you tested. For visual changes, add a screenshot.

By contributing you agree to the [Code of Conduct](CODE_OF_CONDUCT.md) and to
license your code under Apache-2.0.

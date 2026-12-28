# The recordings of Sheikh Hossam Hassanein

The Fajr adhan, the adhan of the other prayers, and the phrases of the floating
dhikr reminder, in the voice of Sheikh Hossam Hassanein (الشيخ حسام حسنين).

They are not open source and are **not in this repository**. The licence of the
code does not cover them. Official builds include them; any other
build plays the CC0 adhan listed in [licenses.md](licenses.md).

## الترخيص

© 2026 الشيخ حسام حسنين. جميع الحقوق محفوظة.

يأذن صاحب الصوت لتطبيق «ونس المسلم» وحده بتضمين هذه التسجيلات وتشغيلها داخل
التطبيق. لا يجوز استخراجها أو نسخها أو مشاركتها أو نشرها أو استخدامها
خارج التطبيق، ولا في أي تطبيق أو عمل آخر، إلا بإذن كتابي منه.

## Licence

© 2026 Sheikh Hossam Hassanein. All rights reserved.

The reciter permits the application "ونس المسلم" (Wanas AlMuslim), and only it,
to include these recordings and play them inside the app. Extracting, copying,
sharing, publishing or using them outside the app, or in any other app or work,
is not allowed without his written permission.

## For maintainers

Keep the original recordings outside the repository, as `adhan.opus`,
`adhan-fajr.opus`, `iqama.opus` and `tasbih.opus`. Clean them first, then seal:

```bash
python3 tools/audio/enhance.py path/to/deep-filter
```

```bash
python3 tools/audio/seal.py
```

`enhance.py` writes `~/Documents/wanas-private-audio/enhanced/`, which `seal.py`
takes when it exists. The denoiser runs in a sandbox with no network. A release
build takes its recordings from the private assets repository, so the same four
files go there.

It silences the pauses of the adhan, raises a quiet recording, cuts the reminder phrases
apart (`TASBIH_ORDER` says which is which; while it is empty the reminder plays one at random), encrypts everything into
`android/app/src/main/assets/sealed/` and keeps the key in
`android/private.properties`; git ignores both. The app decrypts them in memory
to play them. Unzipping the APK gives no sound file. Someone who takes the app
apart can still find the key, as with any app that plays a sound.

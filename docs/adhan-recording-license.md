# The recordings of Sheikh Hossam Hassanein

The Fajr adhan, the adhan of the other prayers, and the phrases of the floating
dhikr reminder, in the voice of Sheikh Hossam Hassanein (الشيخ حسام حسنين).

They are not open source and are **not in this repository**. The Apache 2.0
licence of the code does not cover them. Official builds include them; any other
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

Keep the original recordings outside the repository, as `adhan.opus` and
`adhan-fajr.opus` and `tasbih.opus`. Before building a release run:

```bash
python3 tools/audio/seal.py ~/Documents/wanas-private-audio/originals
```

It silences the pauses of the adhan, raises its level, cuts the reminder phrases
apart (`TASBIH_ORDER` says which is which), encrypts everything into
`android/app/src/main/assets/sealed/` and keeps the key in
`android/private.properties`; git ignores both. The app decrypts them in memory
to play them. Unzipping the APK gives no sound file. Someone who takes the app
apart can still find the key, as with any app that plays a sound.

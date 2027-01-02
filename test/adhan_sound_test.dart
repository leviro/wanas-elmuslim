import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:wanasmuslim/data/prayer/prayer_config.dart';
import 'package:wanasmuslim/data/prayer/prayer_kind.dart';
import 'package:wanasmuslim/data/reminders/adhan_backend.dart';
import 'package:wanasmuslim/data/reminders/adhan_voices.dart';
import 'package:wanasmuslim/data/reminders/notification_service.dart';
import 'package:wanasmuslim/data/reminders/reminder_plan.dart';
import 'package:wanasmuslim/data/reminders/reminder_settings.dart';
import 'package:wanasmuslim/features/prayer/prayer_alert_screen.dart';
import 'package:wanasmuslim/features/reminders/reminders_screen.dart';

import 'reminder_service_test.dart' show FakeNotificationBackend;
import 'support.dart';

class _FakeAdhan implements AdhanBackend {
  final List<AdhanAlarm> tested = <AdhanAlarm>[];
  int stopCalls = 0;
  bool reciter = false;
  ({String uri, String name})? file;

  @override
  Future<bool> phoneSilent() async => false;

  @override
  Future<bool> hasDhikrVoice() async => false;

  @override
  Future<bool> hasReciter() async => reciter;

  @override
  Future<void> schedule(List<AdhanAlarm> alarms) async {}

  @override
  Future<void> test(AdhanAlarm alarm) async => tested.add(alarm);

  @override
  Future<void> stop() async => stopCalls++;

  @override
  Future<({String uri, String name})?> pickSound() async => file;

  @override
  Future<Set<AdhanPermission>> missing() async => const <AdhanPermission>{};

  @override
  Future<void> request(AdhanPermission permission) async {}
}

Future<TestServices> _open(
  WidgetTester tester,
  _FakeAdhan adhan, {
  bool notifications = true,
}) async {
  final base = (await tester.runAsync(openTestServices))!;
  if (!notifications) return base;
  final service = NotificationService(
    user: base.user,
    backend: FakeNotificationBackend(),
    adhan: adhan,
  );
  await tester.runAsync(service.init);
  final services = (await tester.runAsync(
    () => openTestServices(notifications: service),
  ))!;
  addTearDown(service.dispose);
  return services;
}

Future<void> _scrollTo(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    250,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.pumpAndSettle();
}

AdhanAlarm _alarm(
  ReminderSettings settings,
  PrayerKind kind, {
  AlertEvent event = AlertEvent.adhan,
}) => adhanAlarm(
  settings,
  kind,
  event: event,
  at: DateTime(2026, 12, 25, 9, 30),
  title: 't',
  body: 'b',
);

Finder _sectionCard(String title) => find
    .ancestor(of: find.text(title).first, matching: find.byType(Card))
    .first;

void main() {
  test('old saved JSON decodes with the same behaviour', () {
    const old = '''
{
  "prayers": {
    "fajr": {
      "adhan": true,
      "before": 10,
      "iqama": 15,
      "styles": {
        "adhan": {
          "popup": true,
          "silent": true,
          "dnd": true,
          "sound": "/sounds/old-adhan.mp3",
          "soundName": "أذان قديم"
        }
      }
    },
    "dhuhr": {"adhan": true, "before": 0, "iqama": 0}
  },
  "morning": {"on": false, "every": 60},
  "evening": {"on": false, "every": 60},
  "askAfterPrayer": false,
  "sleep": {"on": false, "minutes": 1350},
  "afterPrayerOn": false,
  "afterPrayerMinutes": 15,
  "custom": [],
  "alarmClock": false,
  "adhanVolume": 70,
  "stopOnVolume": true,
  "fasting": [],
  "fajrQuestions": 0
}
''';
    final ReminderSettings saved = ReminderSettings.decode(old);
    expect(saved.adhanVolume, 70);
    expect(saved.adhanVoice, isNull);
    expect(saved.adhanVoiceName, isNull);

    final PrayerAlert fajr = saved.alert(PrayerKind.fajr);
    expect(fajr.volume, isNull);
    expect(fajr.hasOwnVoice, isTrue);
    expect(fajr.style(AlertEvent.adhan).sound, '/sounds/old-adhan.mp3');
    expect(_alarm(saved, PrayerKind.fajr).sound, '/sounds/old-adhan.mp3');
    expect(_alarm(saved, PrayerKind.fajr).volume, 70);
    expect(
      _alarm(saved, PrayerKind.fajr, event: AlertEvent.before).volume,
      isNull,
    );

    // A prayer with no own choice keeps following the general settings.
    expect(saved.alert(PrayerKind.dhuhr).hasOwnSound, isFalse);
    expect(saved.alert(PrayerKind.dhuhr).iqamaMinutes, isNull);
    expect(saved.effectiveIqamaMinutes(PrayerKind.dhuhr), 0);
    expect(saved.alert(PrayerKind.fajr).iqamaMinutes, 15);
    expect(saved.effectiveIqamaMinutes(PrayerKind.fajr), 15);
    expect(saved.iqamaOn, isFalse);
    expect(saved.iqamaVoice, isNull);
    expect(_alarm(saved, PrayerKind.dhuhr).sound, isNull);
    expect(_alarm(saved, PrayerKind.dhuhr).volume, 70);

    final ReminderSettings withGeneral = saved.copyWith(
      adhanVoice: () => (uri: 'raw:adhan_nabawi', name: 'أذان المسجد النبوي'),
      prayers: <PrayerKind, PrayerAlert>{
        ...saved.prayers,
        PrayerKind.dhuhr: saved
            .alert(PrayerKind.dhuhr)
            .copyWith(volume: () => 40),
      },
    );
    final ReminderSettings back = ReminderSettings.decode(withGeneral.encode());
    expect(back.adhanVoice, 'raw:adhan_nabawi');
    expect(back.adhanVoiceName, 'أذان المسجد النبوي');
    expect(back.alert(PrayerKind.dhuhr).volume, 40);
    expect(
      back.alert(PrayerKind.fajr).style(AlertEvent.adhan).sound,
      '/sounds/old-adhan.mp3',
    );
  });

  test('general voice applies to all but Fajr, and explicit default stays', () {
    const settings = ReminderSettings(
      adhanVolume: 80,
      adhanVoice: 'raw:adhan_nabawi',
      adhanVoiceName: 'أذان المسجد النبوي',
      prayers: <PrayerKind, PrayerAlert>{
        PrayerKind.fajr: PrayerAlert(adhan: true, volume: 55),
        PrayerKind.dhuhr: PrayerAlert(adhan: true),
        PrayerKind.asr: PrayerAlert(
          adhan: true,
          styles: <AlertEvent, AlertStyle>{
            AlertEvent.adhan: AlertStyle(
              popup: true,
              ringInSilent: true,
              ringInDnd: true,
              sound: kAppDefaultSound,
            ),
          },
        ),
        PrayerKind.maghrib: PrayerAlert(
          adhan: true,
          styles: <AlertEvent, AlertStyle>{
            AlertEvent.adhan: AlertStyle(
              popup: true,
              ringInSilent: true,
              ringInDnd: true,
              sound: 'raw:adhan_khalaf_1',
              soundName: 'أذان أحمد خلف ١',
            ),
          },
        ),
        PrayerKind.isha: PrayerAlert(adhan: true, volume: 30),
      },
    );

    // Fajr keeps its own default and its own volume.
    expect(_alarm(settings, PrayerKind.fajr).sound, isNull);
    expect(_alarm(settings, PrayerKind.fajr).volume, 55);

    // A prayer with no choice follows the general voice and volume.
    expect(_alarm(settings, PrayerKind.dhuhr).sound, 'raw:adhan_nabawi');
    expect(_alarm(settings, PrayerKind.dhuhr).volume, 80);

    // Choosing the app default on purpose is not the same as following.
    expect(_alarm(settings, PrayerKind.asr).sound, isNull);
    expect(_alarm(settings, PrayerKind.asr).volume, 80);

    // An own voice stays.
    expect(_alarm(settings, PrayerKind.maghrib).sound, 'raw:adhan_khalaf_1');

    // The iqama keeps its own sound but follows the prayer's volume choice.
    expect(_alarm(settings, PrayerKind.isha).sound, 'raw:adhan_nabawi');
    expect(
      _alarm(settings, PrayerKind.isha, event: AlertEvent.iqama).sound,
      isNull,
    );
    expect(
      _alarm(settings, PrayerKind.isha, event: AlertEvent.iqama).volume,
      30,
    );
    expect(
      _alarm(settings, PrayerKind.dhuhr, event: AlertEvent.before).volume,
      isNull,
    );
  });

  test('clearing overrides keeps other event choices', () {
    const settings = ReminderSettings(
      prayers: <PrayerKind, PrayerAlert>{
        PrayerKind.fajr: PrayerAlert(
          adhan: true,
          volume: 45,
          styles: <AlertEvent, AlertStyle>{
            AlertEvent.adhan: AlertStyle(
              popup: false,
              ringInSilent: false,
              sound: 'raw:adhan_khalaf_1',
              soundName: 'أذان أحمد خلف ١',
            ),
            AlertEvent.before: AlertStyle(
              sound: '/sounds/my-tone.mp3',
              soundName: 'نغمتي',
            ),
          },
        ),
      },
    );
    final ReminderSettings cleared = settings.clearSoundOverrides();
    final PrayerAlert fajr = cleared.alert(PrayerKind.fajr);
    expect(fajr.volume, isNull);
    expect(fajr.hasOwnSound, isFalse);
    expect(fajr.style(AlertEvent.adhan).sound, isNull);
    expect(fajr.style(AlertEvent.adhan).popup, isFalse);
    expect(fajr.style(AlertEvent.adhan).ringInSilent, isFalse);
    expect(fajr.style(AlertEvent.before).sound, '/sounds/my-tone.mp3');
  });

  testWidgets('central sound section is above prayers and picks a shared voice', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final adhan = _FakeAdhan();
    final services = await _open(tester, adhan);
    await tester.runAsync(
      () => services.user.setReminders(
        const ReminderSettings(
          prayers: <PrayerKind, PrayerAlert>{
            PrayerKind.dhuhr: PrayerAlert(
              adhan: true,
              volume: 20,
              styles: <AlertEvent, AlertStyle>{
                AlertEvent.adhan: AlertStyle(
                  popup: true,
                  ringInSilent: true,
                  ringInDnd: true,
                  sound: 'raw:adhan_khalaf_1',
                  soundName: 'أذان أحمد خلف ١',
                ),
              },
            ),
          },
        ),
      ),
    );
    await pumpScreen(tester, services, const RemindersScreen());

    expect(find.text('صوت الأذان'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('صوت الأذان')).dy,
      lessThan(tester.getTopLeft(find.text('الصلوات')).dy),
    );
    expect(find.textContaining('ما عدا الفجر'), findsOneWidget);

    await tester.tap(find.text(defaultSoundName(AlertEvent.adhan, false)));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'يتبع الإعداد العام'), findsNothing);
    await tester.tap(find.widgetWithText(ListTile, 'أذان المسجد النبوي'));
    await tester.pumpAndSettle();

    final ReminderSettings saved = services.user.reminders;
    expect(saved.adhanVoice, 'raw:adhan_nabawi');
    expect(saved.adhanVoiceName, 'أذان المسجد النبوي');
    expect(find.text('أذان المسجد النبوي'), findsOneWidget);

    // The general test uses the general voice and volume, not Dhuhr's override.
    await tester.tap(find.text('تجربة'));
    await tester.pumpAndSettle();
    expect(adhan.tested, hasLength(1));
    expect(adhan.tested.single.sound, 'raw:adhan_nabawi');
    expect(adhan.tested.single.volume, 100);
    expect(adhan.tested.single.prayer, 'dhuhr');

    await tester.tap(find.text('إيقاف'));
    await tester.pumpAndSettle();
    expect(adhan.stopCalls, 1);
  });

  testWidgets(
    'per-prayer voice follows general, can be explicit default or custom',
    (tester) async {
      final adhan = _FakeAdhan();
      final services = await _open(tester, adhan);
      await tester.runAsync(
        () => services.user.setReminders(
          const ReminderSettings(
            adhanVolume: 70,
            adhanVoice: 'raw:adhan_nabawi',
            adhanVoiceName: 'أذان المسجد النبوي',
          ),
        ),
      );
      await pumpScreen(
        tester,
        services,
        const PrayerAlertScreen(kind: PrayerKind.dhuhr),
      );
      await _scrollTo(tester, find.text('شاشة منبثقة').first);

      final Finder adhanCard = _sectionCard('الأذان');
      expect(
        find.descendant(
          of: adhanCard,
          matching: find.text('يتبع الإعداد العام'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: adhanCard,
          matching: find.text('أذان المسجد النبوي'),
        ),
        findsOneWidget,
      );

      // Pick the app default on purpose: it must differ from following.
      await tester.tap(
        find.descendant(
          of: adhanCard,
          matching: find.text('يتبع الإعداد العام'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(
        find.widgetWithText(
          ListTile,
          defaultSoundName(AlertEvent.adhan, false),
        ),
      );
      await tester.pumpAndSettle();

      ReminderSettings saved = services.user.reminders;
      expect(
        saved.alert(PrayerKind.dhuhr).style(AlertEvent.adhan).sound,
        kAppDefaultSound,
      );
      expect(saved.alert(PrayerKind.dhuhr).hasOwnVoice, isTrue);
      expect(_alarm(saved, PrayerKind.dhuhr).sound, isNull);

      // Back to following the general voice.
      await tester.tap(
        find.descendant(
          of: adhanCard,
          matching: find.text(defaultSoundName(AlertEvent.adhan, false)),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'يتبع الإعداد العام'));
      await tester.pumpAndSettle();

      saved = services.user.reminders;
      expect(
        saved.alert(PrayerKind.dhuhr).style(AlertEvent.adhan).sound,
        isNull,
      );
      expect(saved.alert(PrayerKind.dhuhr).hasOwnVoice, isFalse);
      expect(_alarm(saved, PrayerKind.dhuhr).sound, 'raw:adhan_nabawi');

      // Pick a custom muezzin.
      await tester.tap(
        find.descendant(
          of: adhanCard,
          matching: find.text('يتبع الإعداد العام'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'أذان أحمد خلف ٢'));
      await tester.pumpAndSettle();
      saved = services.user.reminders;
      expect(
        saved.alert(PrayerKind.dhuhr).style(AlertEvent.adhan).sound,
        'raw:adhan_khalaf_2',
      );
      expect(_alarm(saved, PrayerKind.dhuhr).sound, 'raw:adhan_khalaf_2');
    },
  );

  testWidgets('per-prayer volume override follows general or custom', (
    tester,
  ) async {
    final adhan = _FakeAdhan();
    final services = await _open(tester, adhan);
    await tester.runAsync(
      () =>
          services.user.setReminders(const ReminderSettings(adhanVolume: null)),
    );
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.maghrib),
    );
    await _scrollTo(tester, find.text('مستوى صوت الصلاة'));
    expect(
      find.widgetWithText(ChoiceChip, 'يتبع الإعداد العام'),
      findsOneWidget,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'مستوى مخصص'));
    await tester.pumpAndSettle();
    ReminderSettings saved = services.user.reminders;
    expect(saved.alert(PrayerKind.maghrib).volume, 100);
    expect(saved.alert(PrayerKind.maghrib).hasOwnVolume, isTrue);
    expect(_alarm(saved, PrayerKind.maghrib).volume, 100);
    expect(
      _alarm(saved, PrayerKind.maghrib, event: AlertEvent.iqama).volume,
      100,
    );
    expect(
      _alarm(saved, PrayerKind.maghrib, event: AlertEvent.before).volume,
      isNull,
    );

    await tester.tap(find.widgetWithText(ChoiceChip, 'يتبع الإعداد العام'));
    await tester.pumpAndSettle();
    saved = services.user.reminders;
    expect(saved.alert(PrayerKind.maghrib).volume, isNull);
    expect(_alarm(saved, PrayerKind.maghrib).volume, isNull);
  });

  testWidgets('prayer rows show overrides and apply general clears them', (
    tester,
  ) async {
    final adhan = _FakeAdhan();
    final services = await _open(tester, adhan);
    await tester.runAsync(
      () => services.user.setReminders(
        const ReminderSettings(
          prayers: <PrayerKind, PrayerAlert>{
            PrayerKind.fajr: PrayerAlert(adhan: true, volume: 40),
            PrayerKind.dhuhr: PrayerAlert(
              adhan: true,
              styles: <AlertEvent, AlertStyle>{
                AlertEvent.adhan: AlertStyle(
                  popup: true,
                  ringInSilent: true,
                  ringInDnd: true,
                  sound: 'raw:adhan_nabawi',
                  soundName: 'أذان المسجد النبوي',
                ),
              },
            ),
          },
        ),
      ),
    );
    await pumpScreen(tester, services, const RemindersScreen());
    await _scrollTo(tester, find.text('الفجر'));
    expect(find.text('مستوى مخصص'), findsOneWidget);
    expect(find.text('صوت مخصص'), findsOneWidget);

    await _scrollTo(tester, find.text('طبّق العام على كل الصلوات'));
    await tester.tap(find.text('طبّق العام على كل الصلوات'));
    await tester.pumpAndSettle();

    final ReminderSettings saved = services.user.reminders;
    expect(saved.alert(PrayerKind.fajr).volume, isNull);
    expect(saved.alert(PrayerKind.fajr).hasOwnSound, isFalse);
    expect(saved.alert(PrayerKind.dhuhr).style(AlertEvent.adhan).sound, isNull);
    expect(saved.alert(PrayerKind.dhuhr).hasOwnSound, isFalse);
  });

  testWidgets('iOS hides the per-prayer volume controls', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    final services = (await tester.runAsync(openTestServices))!;
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.fajr),
    );
    await _scrollTo(tester, find.text('الإقامة'));
    expect(find.text('مستوى صوت الصلاة'), findsNothing);
    expect(find.text('يتبع الإعداد العام'), findsNothing);
  });

  testWidgets('sound controls fit 360x640 at text scale 1.8', (tester) async {
    final adhan = _FakeAdhan();
    final services = await _open(tester, adhan);
    await tester.runAsync(
      () => services.user.setReminders(
        const ReminderSettings(
          prayers: <PrayerKind, PrayerAlert>{
            PrayerKind.fajr: PrayerAlert(adhan: true, volume: 60),
          },
        ),
      ),
    );
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await pumpScreen(
      tester,
      services,
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.8)),
        child: RemindersScreen(),
      ),
    );
    expect(tester.takeException(), isNull);
    for (int i = 0; i < 8; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }

    await pumpScreen(
      tester,
      services,
      const MediaQuery(
        data: MediaQueryData(textScaler: TextScaler.linear(1.8)),
        child: PrayerAlertScreen(kind: PrayerKind.fajr),
      ),
    );
    expect(tester.takeException(), isNull);
    await _scrollTo(tester, find.text('مستوى صوت الصلاة'));
    expect(tester.takeException(), isNull);
    for (int i = 0; i < 8; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  test('general iqama sound and minutes apply with per-prayer overrides', () {
    const settings = ReminderSettings(
      prayers: <PrayerKind, PrayerAlert>{
        PrayerKind.fajr: PrayerAlert(adhan: false, iqamaMinutes: 25),
        PrayerKind.dhuhr: PrayerAlert(adhan: false, iqamaMinutes: 0),
        PrayerKind.asr: PrayerAlert(
          adhan: false,
          styles: <AlertEvent, AlertStyle>{
            AlertEvent.iqama: AlertStyle(sound: kAppDefaultSound),
          },
        ),
        PrayerKind.maghrib: PrayerAlert(
          adhan: false,
          styles: <AlertEvent, AlertStyle>{
            AlertEvent.iqama: AlertStyle(
              sound: '/sounds/maghrib-iqama.mp3',
              soundName: 'إقامة المغرب',
            ),
          },
        ),
        PrayerKind.isha: PrayerAlert(adhan: false),
      },
      morning: kNoNudge,
      evening: kNoNudge,
      askAfterPrayer: false,
      iqamaOn: true,
      iqamaPlan: {PrayerKind.maghrib: 15},
      iqamaVoice: '/sounds/general-iqama.mp3',
      iqamaVoiceName: 'إقامة عامة',
    );

    expect(settings.anyOn, isTrue);
    expect(settings.effectiveIqamaMinutes(PrayerKind.fajr), 25);
    expect(settings.effectiveIqamaMinutes(PrayerKind.dhuhr), 0);
    expect(settings.effectiveIqamaMinutes(PrayerKind.asr), 15);
    expect(settings.effectiveIqamaMinutes(PrayerKind.maghrib), 15);
    expect(settings.effectiveIqamaMinutes(PrayerKind.isha), 15);

    // Sound resolution: Fajr follows general iqama sound too.
    expect(
      _alarm(settings, PrayerKind.fajr, event: AlertEvent.iqama).sound,
      '/sounds/general-iqama.mp3',
    );
    expect(
      _alarm(settings, PrayerKind.asr, event: AlertEvent.iqama).sound,
      isNull,
    );
    expect(
      _alarm(settings, PrayerKind.maghrib, event: AlertEvent.iqama).sound,
      '/sounds/maghrib-iqama.mp3',
    );
    expect(
      _alarm(settings, PrayerKind.isha, event: AlertEvent.iqama).sound,
      '/sounds/general-iqama.mp3',
    );

    // Plan emits iqama for Fajr (+25), Asr/Maghrib/Isha (+15), skips Dhuhr (0).
    final List<PlannedReminder> plan = planReminders(
      settings: settings,
      prayer: const PrayerConfig(),
      wirdTitles: const <int, String>{},
      now: DateTime(2026, 12, 25, 0, 1),
      days: 1,
    );
    final List<PlannedReminder> iqamas = plan
        .where((r) => r.event == AlertEvent.iqama)
        .toList();
    expect(iqamas.map((r) => r.prayer), [
      PrayerKind.fajr,
      PrayerKind.asr,
      PrayerKind.maghrib,
      PrayerKind.isha,
    ]);
    expect(iqamas.first.body, contains('٢٥'));
    expect(iqamas[1].body, contains('١٥'));

    // Round-trip preserves explicit 0 override and general iqama fields.
    final ReminderSettings decoded = ReminderSettings.decode(settings.encode());
    expect(decoded.iqamaOn, isTrue);
    expect(decoded.plannedIqamaMinutes(PrayerKind.maghrib), 15);
    expect(decoded.iqamaVoice, '/sounds/general-iqama.mp3');
    expect(decoded.iqamaVoiceName, 'إقامة عامة');
    expect(decoded.alert(PrayerKind.dhuhr).iqamaMinutes, 0);
    expect(decoded.alert(PrayerKind.fajr).iqamaMinutes, 25);
    expect(decoded.alert(PrayerKind.isha).iqamaMinutes, isNull);

    // Clearing overrides drops per-prayer iqama minutes and sound.
    final ReminderSettings cleared = decoded.clearSoundOverrides();
    expect(cleared.alert(PrayerKind.fajr).iqamaMinutes, isNull);
    expect(cleared.alert(PrayerKind.dhuhr).iqamaMinutes, isNull);
    expect(cleared.alert(PrayerKind.maghrib).hasOwnIqamaSound, isFalse);
    expect(cleared.effectiveIqamaMinutes(PrayerKind.dhuhr), 15);
  });

  testWidgets(
    'central iqama section sets minutes, bundled/file sound, and previews',
    (tester) async {
      final adhan = _FakeAdhan()
        ..reciter = true
        ..file = (uri: '/sounds/my-iqama.mp3', name: 'إقامتي');
      final services = await _open(tester, adhan);
      await tester.runAsync(
        () => services.user.setReminders(
          const ReminderSettings(
            prayers: <PrayerKind, PrayerAlert>{
              PrayerKind.dhuhr: PrayerAlert(
                adhan: true,
                volume: 25,
                styles: <AlertEvent, AlertStyle>{
                  AlertEvent.iqama: AlertStyle(
                    sound: '/sounds/dhuhr-iqama.mp3',
                    soundName: 'إقامة الظهر',
                  ),
                },
              ),
            },
          ),
        ),
      );
      await pumpScreen(tester, services, const RemindersScreen());

      await _scrollTo(tester, find.text('الإقامة بعد الأذان'));
      await tester.tap(find.text('الإقامة بعد الأذان'));
      await tester.pumpAndSettle();
      expect(
        [
          for (final kind in kAdhanPrayers)
            services.user.reminders.effectiveIqamaMinutes(kind),
        ],
        [25, 15, 15, 10, 15],
      );
      final Finder plusFive = find.byKey(const ValueKey('iqama:الفجر:5'));
      await _scrollTo(tester, plusFive);
      await tester.tap(plusFive);
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('iqama:الفجر:-1')));
      await tester.pumpAndSettle();
      expect(
        services.user.reminders.effectiveIqamaMinutes(PrayerKind.fajr),
        29,
      );

      // Bundled iqama option appears beside reciter's recording.
      await _scrollTo(tester, find.text('صوت الإقامة'));
      await tester.tap(find.text('صوت الإقامة'));
      await tester.pumpAndSettle();
      expect(find.text('إقامة الشيخ حسام حسنين'), findsAtLeastNWidgets(1));
      expect(find.widgetWithText(ListTile, kBundledIqama.name), findsOneWidget);
      await tester.tap(find.widgetWithText(ListTile, kBundledIqama.name));
      await tester.pumpAndSettle();
      expect(services.user.reminders.iqamaVoice, kBundledIqama.uri);

      // Pick a file from phone.
      await tester.tap(find.text('صوت الإقامة'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ListTile, 'اختر ملفاً من الهاتف'));
      await tester.pumpAndSettle();
      expect(services.user.reminders.iqamaVoice, '/sounds/my-iqama.mp3');
      expect(services.user.reminders.iqamaVoiceName, 'إقامتي');

      // Preview plays the general iqama sound and general volume.
      await _scrollTo(tester, find.text('تجربة الإقامة'));
      await tester.tap(find.text('تجربة الإقامة'));
      await tester.pumpAndSettle();
      expect(adhan.tested, hasLength(1));
      expect(adhan.tested.single.event, 'iqama');
      expect(adhan.tested.single.sound, '/sounds/my-iqama.mp3');
      expect(adhan.tested.single.volume, 100);

      await tester.tap(find.byTooltip('إيقاف الإقامة'));
      await tester.pumpAndSettle();
      expect(adhan.stopCalls, 1);

      // Turning iqama off and on keeps the minutes.
      await tester.drag(find.byType(ListView), const Offset(0, 1500));
      await tester.pumpAndSettle();
      await _scrollTo(tester, find.text('الإقامة بعد الأذان'));
      await tester.tap(find.text('الإقامة بعد الأذان'));
      await tester.pumpAndSettle();
      expect(services.user.reminders.anyIqama, isFalse);
      await tester.tap(find.text('الإقامة بعد الأذان'));
      await tester.pumpAndSettle();
      expect(
        services.user.reminders.effectiveIqamaMinutes(PrayerKind.fajr),
        29,
      );
    },
  );

  testWidgets('per-prayer iqama minutes and sound follow general or override', (
    tester,
  ) async {
    final adhan = _FakeAdhan();
    final services = await _open(tester, adhan);
    await tester.runAsync(
      () => services.user.setReminders(
        const ReminderSettings(
          iqamaOn: true,
          iqamaVoice: '/sounds/general-iqama.mp3',
          iqamaVoiceName: 'إقامة عامة',
        ),
      ),
    );
    await pumpScreen(
      tester,
      services,
      const PrayerAlertScreen(kind: PrayerKind.asr),
    );
    await _scrollTo(tester, find.text('الإقامة'));
    final Finder iqamaCard = _sectionCard('الإقامة');
    await _scrollTo(
      tester,
      find.descendant(of: iqamaCard, matching: find.text('إقامة عامة')),
    );

    // Both minutes and sound show following general.
    expect(
      find.descendant(
        of: iqamaCard,
        matching: find.text('يتبع الإعداد العام: ١٥ دقيقة'),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(of: iqamaCard, matching: find.text('إقامة عامة')),
      findsOneWidget,
    );

    // Override minutes to 20.
    await tester.tap(
      find.descendant(of: iqamaCard, matching: find.text('٢٠ د')),
    );
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.asr).iqamaMinutes, 20);

    // Override sound to explicit app default.
    await tester.tap(
      find.descendant(of: iqamaCard, matching: find.text('إقامة عامة')),
    );
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(ListTile, defaultSoundName(AlertEvent.iqama, false)),
    );
    await tester.pumpAndSettle();
    expect(
      services.user.reminders
          .alert(PrayerKind.asr)
          .style(AlertEvent.iqama)
          .sound,
      kAppDefaultSound,
    );

    // Turn iqama explicitly off for Asr while general is 15.
    await tester.drag(find.byType(ListView), const Offset(0, 300));
    await tester.pumpAndSettle();
    final Finder iqamaSwitch = find
        .descendant(of: iqamaCard, matching: find.byType(Switch))
        .first;
    await tester.tap(iqamaSwitch);
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.asr).iqamaMinutes, 0);
    expect(
      find.textContaining('موقوفة لهذه الصلاة (الإعداد العام: ١٥ دقيقة)'),
      findsOneWidget,
    );

    // Restore following general minutes.
    await tester.tap(
      find.descendant(of: iqamaCard, matching: find.text('يتبع الإعداد العام')),
    );
    await tester.pumpAndSettle();
    expect(services.user.reminders.alert(PrayerKind.asr).iqamaMinutes, isNull);
    expect(services.user.reminders.effectiveIqamaMinutes(PrayerKind.asr), 15);
  });
}

/// What the user asked to be reminded of, stored as JSON in `app_settings`.
/// Everything is off until the user turns it on.
library;

import '../fasting.dart';
import 'dart:convert';

import '../prayer/prayer_kind.dart';
import '../user_store.dart';

/// The prayers that have an adhan.
const List<PrayerKind> kAdhanPrayers = [
  PrayerKind.fajr,
  PrayerKind.dhuhr,
  PrayerKind.asr,
  PrayerKind.maghrib,
  PrayerKind.isha,
];

/// Alerts around one prayer. A minutes value of 0 turns that alert off.
/// The three moments of a prayer the app can announce.
enum AlertEvent { before, adhan, iqama }

/// The longest a "before the prayer" or iqama alert can be from the adhan.
const int kMaxAlertMinutes = 60;

/// Stored in [AlertStyle.sound] when the user picks the app's default voice for
/// one prayer on purpose, so it stays different from following the general
/// voice.
const String kAppDefaultSound = 'app:default';

/// How one of a prayer's alerts looks and sounds.
class AlertStyle {
  const AlertStyle({
    this.popup = false,
    this.ringInSilent = false,
    this.ringInDnd = false,
    this.sound,
    this.soundName,
  });

  /// The adhan opens a window and sounds even on a silent phone. The other two
  /// stay quiet notifications unless the user asks for more, so a phone does
  /// not ring out in the mosque before the iqama.
  static const AlertStyle adhanDefault = AlertStyle(
    popup: true,
    ringInSilent: true,
    ringInDnd: true,
  );

  static const AlertStyle quietDefault = AlertStyle();

  static AlertStyle defaultFor(AlertEvent event) =>
      event == AlertEvent.adhan ? adhanDefault : quietDefault;

  /// Opens a window over the screen, with a stop button.
  final bool popup;

  /// Sounds on the alarm volume even when the phone is silent.
  final bool ringInSilent;

  /// Sounds while Do Not Disturb is on.
  final bool ringInDnd;

  /// A sound file the user added, and its name. Null follows the general voice
  /// for the adhan and iqama events (and is the app's sound for before).
  /// [kAppDefaultSound] is an explicit choice of the app's default voice.
  final String? sound;
  final String? soundName;

  AlertStyle copyWith({
    bool? popup,
    bool? ringInSilent,
    bool? ringInDnd,
    ({String uri, String name})? Function()? sound,
  }) {
    final picked = sound?.call();
    return AlertStyle(
      popup: popup ?? this.popup,
      ringInSilent: ringInSilent ?? this.ringInSilent,
      ringInDnd: ringInDnd ?? this.ringInDnd,
      sound: sound == null ? this.sound : picked?.uri,
      soundName: sound == null ? soundName : picked?.name,
    );
  }

  Map<String, Object> toJson() => {
    'popup': popup,
    'silent': ringInSilent,
    'dnd': ringInDnd,
    'sound': ?sound,
    'soundName': ?soundName,
  };

  static AlertStyle fromJson(Object? j, AlertStyle fallback) {
    if (j is! Map<String, Object?>) return fallback;
    return AlertStyle(
      popup: j['popup'] as bool? ?? fallback.popup,
      ringInSilent: j['silent'] as bool? ?? fallback.ringInSilent,
      // Saved before this setting: it sounded under Do Not Disturb only where
      // it rang on a silent phone.
      ringInDnd:
          j['dnd'] as bool? ?? j['silent'] as bool? ?? fallback.ringInDnd,
      sound: j['sound'] as String?,
      soundName: j['soundName'] as String?,
    );
  }
}

class PrayerAlert {
  const PrayerAlert({
    this.adhan = true,
    this.beforeMinutes = 0,
    this.iqamaMinutes,
    this.styles = const {},
    this.volume,
  });

  /// On unless the user turns it off.
  final bool adhan;

  /// "The prayer is near", this long before the adhan. 0 is off.
  final int beforeMinutes;

  /// This prayer's own iqama minutes after the adhan (0 is explicitly off).
  /// Null follows the general [ReminderSettings.iqamaMinutes].
  final int? iqamaMinutes;

  /// Only the moments the user changed.
  final Map<AlertEvent, AlertStyle> styles;

  /// This prayer's own alarm volume, 0 to 100. Null follows the general one.
  final int? volume;

  AlertStyle style(AlertEvent event) =>
      styles[event] ?? AlertStyle.defaultFor(event);

  bool get anyOn => adhan || beforeMinutes > 0 || (iqamaMinutes ?? 0) > 0;

  /// Whether this prayer has a volume, adhan voice, or iqama override of its own.
  bool get hasOwnVolume => volume != null;
  bool get hasOwnVoice => style(AlertEvent.adhan).sound != null;
  bool get hasOwnIqamaSound => style(AlertEvent.iqama).sound != null;
  bool get hasOwnIqamaMinutes => iqamaMinutes != null;
  bool get hasOwnSound => hasOwnVolume || hasOwnVoice || hasOwnIqamaSound;
  bool get hasOwnOverride => hasOwnSound || hasOwnIqamaMinutes;

  /// Drops this prayer's own volume, adhan/iqama voices and iqama minutes,
  /// keeping every other choice such as the before sound and popup options.
  PrayerAlert clearSoundOverrides() => PrayerAlert(
    adhan: adhan,
    beforeMinutes: beforeMinutes,
    styles: {
      for (final MapEntry(:key, :value) in styles.entries)
        if (key == AlertEvent.adhan || key == AlertEvent.iqama)
          key: value.copyWith(sound: () => null)
        else
          key: value,
    },
  );

  PrayerAlert withStyle(AlertEvent event, AlertStyle style) =>
      copyWith(styles: {...styles, event: style});

  PrayerAlert copyWith({
    bool? adhan,
    int? beforeMinutes,
    int? Function()? iqamaMinutes,
    Map<AlertEvent, AlertStyle>? styles,
    int? Function()? volume,
  }) => PrayerAlert(
    adhan: adhan ?? this.adhan,
    beforeMinutes: (beforeMinutes ?? this.beforeMinutes).clamp(
      0,
      kMaxAlertMinutes,
    ),
    iqamaMinutes: iqamaMinutes == null
        ? this.iqamaMinutes
        : iqamaMinutes()?.clamp(0, kMaxAlertMinutes),
    styles: styles ?? this.styles,
    volume: volume == null ? this.volume : volume()?.clamp(0, 100),
  );

  Map<String, Object> toJson() => {
    'adhan': adhan,
    'before': beforeMinutes,
    'iqama': ?iqamaMinutes,
    if (styles.isNotEmpty)
      'styles': {for (final e in styles.entries) e.key.name: e.value.toJson()},
    'volume': ?volume,
  };

  static PrayerAlert fromJson(
    Map<String, Object?> j, {
    bool hasCentralIqama = false,
  }) {
    final styles = j['styles'];
    final int? rawIqama = j['iqama'] as int?;
    final int? parsedIqama = rawIqama == null
        ? null
        : (!hasCentralIqama && rawIqama <= 0)
        ? null
        : rawIqama.clamp(0, kMaxAlertMinutes);
    return PrayerAlert(
      adhan: j['adhan'] != false,
      beforeMinutes: ((j['before'] as int?) ?? 0).clamp(0, kMaxAlertMinutes),
      iqamaMinutes: parsedIqama,
      styles: {
        if (styles is Map<String, Object?>)
          for (final event in AlertEvent.values)
            if (styles[event.name] != null)
              event: AlertStyle.fromJson(
                styles[event.name],
                AlertStyle.defaultFor(event),
              ),
      },
      volume: (j['volume'] as int?)?.clamp(0, 100),
    );
  }
}

/// A daily reminder at a time of day the user picks.
class DailyReminder {
  const DailyReminder({required this.minutes, this.on = false});

  final bool on;

  /// Minutes after local midnight.
  final int minutes;

  int get hour => minutes ~/ 60;
  int get minute => minutes % 60;

  DailyReminder copyWith({bool? on, int? minutes}) =>
      DailyReminder(on: on ?? this.on, minutes: minutes ?? this.minutes);

  Map<String, Object> toJson() => {'on': on, 'minutes': minutes};

  static DailyReminder fromJson(Object? j, DailyReminder fallback) =>
      j is Map<String, Object?>
      ? DailyReminder(
          on: j['on'] == true,
          minutes: (j['minutes'] as int?) ?? fallback.minutes,
        )
      : fallback;
}

/// A reminder the user wrote, optionally tied to one of their wirds.
class CustomReminder {
  const CustomReminder({
    required this.id,
    required this.title,
    required this.minutes,
    this.weekdays = const {1, 2, 3, 4, 5, 6, 7},
    this.wirdId,
    this.on = true,
  });

  /// Unique among the custom reminders, from 1 to 999.
  final int id;
  final String title;
  final int minutes;

  /// Days it repeats on, as [DateTime.weekday] numbers.
  final Set<int> weekdays;
  final int? wirdId;
  final bool on;

  CustomReminder copyWith({
    String? title,
    int? minutes,
    Set<int>? weekdays,
    int? wirdId,
    bool? on,
  }) => CustomReminder(
    id: id,
    title: title ?? this.title,
    minutes: minutes ?? this.minutes,
    weekdays: weekdays ?? this.weekdays,
    wirdId: wirdId ?? this.wirdId,
    on: on ?? this.on,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'minutes': minutes,
    'weekdays': weekdays.toList()..sort(),
    'wird': wirdId,
    'on': on,
  };

  static CustomReminder fromJson(Map<String, Object?> j) => CustomReminder(
    id: j['id'] as int,
    title: j['title'] as String,
    minutes: j['minutes'] as int,
    weekdays: {for (final d in j['weekdays'] as List) d as int},
    wirdId: j['wird'] as int?,
    on: j['on'] == true,
  );
}

/// Reminders for the morning or the evening adhkar, repeated until they are
/// ticked.
class AdhkarNudge {
  const AdhkarNudge({
    this.on = true,
    this.start,
    this.every = 60,
    this.times = const [],
  });

  final bool on;

  /// Minute of the day of the first reminder. Null follows the sun: after
  /// sunrise in the morning, after sunset in the evening.
  final int? start;

  /// Minutes between reminders; 0 reminds once.
  final int every;

  /// Minutes of the day picked by the user. When there are any they replace
  /// [start] and [every].
  final List<int> times;

  AdhkarNudge copyWith({
    bool? on,
    int? Function()? start,
    int? every,
    List<int>? times,
  }) => AdhkarNudge(
    on: on ?? this.on,
    start: start == null ? this.start : start(),
    every: every ?? this.every,
    times: times ?? this.times,
  );

  Map<String, Object> toJson() => {
    'on': on,
    'start': ?start,
    'every': every,
    if (times.isNotEmpty) 'times': times,
  };

  static AdhkarNudge fromJson(Object? j) {
    if (j is! Map<String, Object?>) return const AdhkarNudge();
    bool inDay(int m) => m >= 0 && m < 24 * 60;
    final start = j['start'] as int?;
    final every = j['every'] as int? ?? 60;
    return AdhkarNudge(
      on: j['on'] != false,
      start: start != null && inDay(start) ? start : null,
      every: every == 0 || every >= 15 ? every : 60,
      times: [...(j['times'] as List?)?.cast<int>().where(inDay) ?? const []],
    );
  }
}

/// The iqama's minutes after the adhan when the user has set none.
const int kDefaultIqamaMinutes = 15;

/// The iqama minutes each prayer starts with when iqama is turned on.
const Map<PrayerKind, int> kIqamaTemplate = {
  PrayerKind.fajr: 25,
  PrayerKind.dhuhr: 15,
  PrayerKind.asr: 15,
  PrayerKind.maghrib: 10,
  PrayerKind.isha: 15,
};

/// How many sums the Fajr alarm can ask. Zero turns them off.
const List<int> kFajrQuestionChoices = [0, 1, 3, 5];

class ReminderSettings {
  const ReminderSettings({
    this.prayers = const {},
    this.morning = const AdhkarNudge(),
    this.evening = const AdhkarNudge(),
    this.askAfterPrayer = true,
    this.sleep = const DailyReminder(minutes: 22 * 60 + 30),
    this.afterPrayerOn = false,
    this.afterPrayerMinutes = 15,
    this.custom = const [],
    this.alarmClock = false,
    this.adhanVolume = 100,
    this.adhanVoice,
    this.adhanVoiceName,
    this.iqamaOn = false,
    this.iqamaPlan = const {},
    this.iqamaVoice,
    this.iqamaVoiceName,
    this.stopOnVolume = false,
    this.fasting = const {},
    this.fajrQuestions = 0,
  });

  final Map<PrayerKind, PrayerAlert> prayers;
  final AdhkarNudge morning;
  final AdhkarNudge evening;

  /// Ask whether they prayed, when a prayer is still unticked a while after
  /// its adhan.
  final bool askAfterPrayer;
  final DailyReminder sleep;

  /// The adhkar after each prayer, this long after its adhan.
  final bool afterPrayerOn;
  final int afterPrayerMinutes;
  final List<CustomReminder> custom;

  /// Schedule through the system alarm clock. It fires on time on phones that
  /// delay ordinary reminders, and shows the alarm icon in the status bar.
  final bool alarmClock;

  /// The alarm volume while the adhan or the iqama plays, 0 to 100. The phone's
  /// own volume comes back afterwards. Null never touches it.
  final int? adhanVolume;

  /// The muezzin voice for the adhan of every prayer that has no voice of its
  /// own. Null is the app's default voice. Fajr keeps its own default.
  final String? adhanVoice;
  final String? adhanVoiceName;

  /// Whether prayers without an override of their own have an iqama.
  final bool iqamaOn;

  /// Minutes the user changed from [kIqamaTemplate].
  final Map<PrayerKind, int> iqamaPlan;

  /// The iqama sound for every prayer that has no iqama sound of its own.
  /// Null is the app's default iqama sound.
  final String? iqamaVoice;
  final String? iqamaVoiceName;

  /// Whether a press of either volume key silences the adhan.
  final bool stopOnVolume;

  /// The fasts to be reminded of the evening before.
  final Set<FastKind> fasting;

  /// Sums the Fajr alarm asks before it stops: one of [kFajrQuestionChoices].
  final int fajrQuestions;

  PrayerAlert alert(PrayerKind kind) => prayers[kind] ?? const PrayerAlert();

  /// The general iqama minutes of [kind], whether or not iqama is on.
  int plannedIqamaMinutes(PrayerKind kind) =>
      iqamaPlan[kind] ?? kIqamaTemplate[kind] ?? kDefaultIqamaMinutes;

  /// The iqama minutes after the adhan in effect for [kind]. 0 is off.
  int effectiveIqamaMinutes(PrayerKind kind) =>
      alert(kind).iqamaMinutes ?? (iqamaOn ? plannedIqamaMinutes(kind) : 0);

  /// Whether any prayer has an iqama.
  bool get anyIqama => kAdhanPrayers.any((k) => effectiveIqamaMinutes(k) > 0);

  /// Turns iqama on or off for all prayers. Minutes a prayer had of its own
  /// move into [iqamaPlan], so that turning it off and on keeps them.
  ReminderSettings withIqama(bool on) => copyWith(
    iqamaOn: on,
    iqamaPlan: {
      ...iqamaPlan,
      for (final kind in kAdhanPrayers)
        if ((alert(kind).iqamaMinutes ?? 0) > 0)
          kind: alert(kind).iqamaMinutes!,
    },
    prayers: {
      for (final MapEntry(:key, :value) in prayers.entries)
        key: value.copyWith(iqamaMinutes: () => null),
    },
  );

  /// Sets the general iqama minutes of [kind], replacing its override.
  ReminderSettings withIqamaMinutes(PrayerKind kind, int minutes) => copyWith(
    iqamaPlan: {...iqamaPlan, kind: minutes.clamp(1, kMaxAlertMinutes)},
    prayers: {
      ...prayers,
      if (prayers[kind] case final alert?)
        kind: alert.copyWith(iqamaMinutes: () => null),
    },
  );

  /// Whether anything at all would be scheduled.
  bool get anyOn =>
      kAdhanPrayers.any(
        (k) =>
            alert(k).adhan ||
            alert(k).beforeMinutes > 0 ||
            effectiveIqamaMinutes(k) > 0,
      ) ||
      morning.on ||
      evening.on ||
      sleep.on ||
      askAfterPrayer ||
      afterPrayerOn ||
      fasting.isNotEmpty ||
      custom.any((c) => c.on);

  ReminderSettings copyWith({
    Map<PrayerKind, PrayerAlert>? prayers,
    AdhkarNudge? morning,
    AdhkarNudge? evening,
    bool? askAfterPrayer,
    DailyReminder? sleep,
    bool? afterPrayerOn,
    int? afterPrayerMinutes,
    List<CustomReminder>? custom,
    bool? alarmClock,
    int? Function()? adhanVolume,
    ({String? uri, String? name})? Function()? adhanVoice,
    bool? iqamaOn,
    Map<PrayerKind, int>? iqamaPlan,
    ({String? uri, String? name})? Function()? iqamaVoice,
    bool? stopOnVolume,
    Set<FastKind>? fasting,
    int? fajrQuestions,
  }) {
    final voice = adhanVoice?.call();
    final iqamaSound = iqamaVoice?.call();
    return ReminderSettings(
      prayers: prayers ?? this.prayers,
      morning: morning ?? this.morning,
      evening: evening ?? this.evening,
      askAfterPrayer: askAfterPrayer ?? this.askAfterPrayer,
      sleep: sleep ?? this.sleep,
      afterPrayerOn: afterPrayerOn ?? this.afterPrayerOn,
      afterPrayerMinutes: afterPrayerMinutes ?? this.afterPrayerMinutes,
      custom: custom ?? this.custom,
      alarmClock: alarmClock ?? this.alarmClock,
      adhanVolume: adhanVolume == null ? this.adhanVolume : adhanVolume(),
      adhanVoice: adhanVoice == null ? this.adhanVoice : voice?.uri,
      adhanVoiceName: adhanVoice == null ? adhanVoiceName : voice?.name,
      iqamaOn: iqamaOn ?? this.iqamaOn,
      iqamaPlan: iqamaPlan ?? this.iqamaPlan,
      iqamaVoice: iqamaVoice == null ? this.iqamaVoice : iqamaSound?.uri,
      iqamaVoiceName: iqamaVoice == null ? iqamaVoiceName : iqamaSound?.name,
      stopOnVolume: stopOnVolume ?? this.stopOnVolume,
      fasting: fasting ?? this.fasting,
      fajrQuestions: fajrQuestions ?? this.fajrQuestions,
    );
  }

  /// Whether every prayer's [event] alert rings on a silent phone.
  bool ringsInSilent(AlertEvent event) =>
      kAdhanPrayers.every((k) => alert(k).style(event).ringInSilent);

  /// Whether every prayer's [event] alert rings during Do Not Disturb.
  bool ringsInDnd(AlertEvent event) =>
      kAdhanPrayers.every((k) => alert(k).style(event).ringInDnd);

  /// Sets how the [event] alert of every prayer rings. Each prayer can still be
  /// changed on its own afterwards.
  ReminderSettings withRinging(AlertEvent event, {bool? silent, bool? dnd}) =>
      copyWith(
        prayers: {
          ...prayers,
          for (final kind in kAdhanPrayers)
            kind: alert(kind).copyWith(
              styles: {
                ...alert(kind).styles,
                event: alert(
                  kind,
                ).style(event).copyWith(ringInSilent: silent, ringInDnd: dnd),
              },
            ),
        },
      );

  /// Drops every prayer's own volume, adhan/iqama voices and iqama minutes so
  /// all follow the general settings.
  ReminderSettings clearSoundOverrides() => copyWith(
    prayers: {
      for (final MapEntry(:key, :value) in prayers.entries)
        key: value.clearSoundOverrides(),
    },
  );

  String encode() => jsonEncode({
    'prayers': {
      for (final MapEntry(:key, :value) in prayers.entries)
        key.name: value.toJson(),
    },
    'morning': morning.toJson(),
    'evening': evening.toJson(),
    'askAfterPrayer': askAfterPrayer,
    'sleep': sleep.toJson(),
    'afterPrayerOn': afterPrayerOn,
    'afterPrayerMinutes': afterPrayerMinutes,
    'custom': [for (final c in custom) c.toJson()],
    'alarmClock': alarmClock,
    'adhanVolume': adhanVolume,
    'adhanVoice': ?adhanVoice,
    'adhanVoiceName': ?adhanVoiceName,
    'iqamaOn': iqamaOn,
    if (iqamaPlan.isNotEmpty)
      'iqamaPlan': {for (final e in iqamaPlan.entries) e.key.name: e.value},
    'iqamaVoice': ?iqamaVoice,
    'iqamaVoiceName': ?iqamaVoiceName,
    'stopOnVolume': stopOnVolume,
    'fasting': [for (final kind in fasting) kind.name],
    'fajrQuestions': fajrQuestions,
  });

  /// Damaged or missing data gives the all-off defaults.
  static ReminderSettings decode(String? raw) {
    if (raw == null) return const ReminderSettings();
    try {
      final j = jsonDecode(raw) as Map<String, Object?>;
      const d = ReminderSettings();
      final prayers = j['prayers'] as Map<String, Object?>? ?? const {};
      // 0.4.0 stored one general number of minutes for all prayers.
      final int oldIqama = ((j['iqamaMinutes'] as int?) ?? 0).clamp(
        0,
        kMaxAlertMinutes,
      );
      final bool hasCentralIqama =
          j.containsKey('iqamaMinutes') || j.containsKey('iqamaOn');
      final plan = j['iqamaPlan'] as Map<String, Object?>? ?? const {};
      return ReminderSettings(
        prayers: {
          for (final kind in kAdhanPrayers)
            if (prayers[kind.name] case final Map<String, Object?> alert)
              kind: PrayerAlert.fromJson(
                alert,
                hasCentralIqama: hasCentralIqama,
              ),
        },
        morning: AdhkarNudge.fromJson(j['morning']),
        evening: AdhkarNudge.fromJson(j['evening']),
        askAfterPrayer: j['askAfterPrayer'] != false,
        sleep: DailyReminder.fromJson(j['sleep'], d.sleep),
        afterPrayerOn: j['afterPrayerOn'] == true,
        afterPrayerMinutes:
            (j['afterPrayerMinutes'] as int?) ?? d.afterPrayerMinutes,
        custom: [
          for (final c in j['custom'] as List? ?? const [])
            CustomReminder.fromJson(c as Map<String, Object?>),
        ],
        alarmClock: j['alarmClock'] == true,
        adhanVolume: j.containsKey('adhanVolume')
            ? j['adhanVolume'] as int?
            : d.adhanVolume,
        adhanVoice: j['adhanVoice'] as String?,
        adhanVoiceName: j['adhanVoiceName'] as String?,
        iqamaOn: j['iqamaOn'] == true || oldIqama > 0,
        iqamaPlan: {
          for (final kind in kAdhanPrayers)
            if (plan[kind.name] case final int minutes)
              kind: minutes.clamp(1, kMaxAlertMinutes)
            else if (oldIqama > 0)
              kind: oldIqama,
        },
        iqamaVoice: j['iqamaVoice'] as String?,
        iqamaVoiceName: j['iqamaVoiceName'] as String?,
        stopOnVolume: j['stopOnVolume'] == true,
        fasting: {
          for (final name in j['fasting'] as List? ?? const [])
            ?FastKind.values.asNameMap()[name],
        },
        fajrQuestions: kFajrQuestionChoices.contains(j['fajrQuestions'])
            ? j['fajrQuestions'] as int
            : 0,
      );
    } on FormatException {
      return const ReminderSettings();
    } on TypeError {
      return const ReminderSettings();
    }
  }
}

extension ReminderStore on UserStore {
  ReminderSettings get reminders =>
      ReminderSettings.decode(setting('reminders'));

  /// The id for a new custom reminder: the lowest that no reminder holds and
  /// no deleted one left ticks under.
  Future<int> nextCustomReminderId() async {
    final held = {for (final r in reminders.custom) r.id};
    final ticked = await checkedIds('custom:');
    int? firstFree;
    for (var id = 1; id <= 999; id++) {
      if (held.contains(id)) continue;
      if (!ticked.contains('custom:$id')) return id;
      firstFree ??= id;
    }
    return firstFree ?? held.length + 1;
  }

  Future<void> setReminders(ReminderSettings value) =>
      setSetting('reminders', value.encode());
}

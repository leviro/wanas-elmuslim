/// The prayer alerts (before the adhan, the adhan, the iqama) are played by
/// Android code of the app's own: a foreground service that sounds on time with
/// the app closed and can show a window with a stop button. This is the line to
/// it.
library;

import 'package:flutter/services.dart';

/// One prayer alert to play.
class AdhanAlarm {
  const AdhanAlarm({
    required this.at,
    required this.prayer,
    this.event = 'adhan',
    required this.title,
    required this.body,
    this.popup = true,
    this.ringInSilent = true,
    this.ringInDnd = true,
    this.alarmClock = true,
    this.sound,
    this.volume,
    this.stopOnVolume = false,
    this.unless,
    this.link,
    this.questions = 0,
  });

  final DateTime at;

  /// `fajr`, `dhuhr`, `asr`, `maghrib` or `isha`.
  final String prayer;

  /// `before`, `adhan` or `iqama`; decides the sound used when none is picked.
  /// `nudge` is a follow-up: an ordinary notification, not played.
  final String event;
  final String title;
  final String body;
  final bool popup;
  final bool ringInSilent;
  final bool ringInDnd;

  /// Schedule through the system alarm clock.
  final bool alarmClock;

  /// A sound the user picked; null is the bundled adhan.
  final String? sound;

  /// 0 to 100 of the alarm volume; null keeps the phone's own.
  final int? volume;

  /// A volume key silences it.
  final bool stopOnVolume;

  /// Sums to answer before it can be stopped.
  final int questions;

  /// For a nudge: the checklist item that silences it once ticked that day,
  /// and where a tap leads.
  final String? unless;
  final String? link;

  Map<String, Object?> toJson() => {
    'at': at.millisecondsSinceEpoch,
    'prayer': prayer,
    'event': event,
    'title': title,
    'body': body,
    'popup': popup,
    'ringInSilent': ringInSilent,
    'ringInDnd': ringInDnd,
    'alarmClock': alarmClock,
    'sound': ?sound,
    'volume': ?volume,
    'stopOnVolume': stopOnVolume,
    'questions': questions,
    'unless': ?unless,
    'link': ?link,
  };
}

/// What the adhan window needs that only the user can allow.
enum AdhanPermission {
  /// Show the window over other apps.
  overlay,

  /// Show it over the lock screen (asked for from Android 14).
  fullScreen,

  /// Keep the app from being stopped to save battery.
  battery,
}

abstract class AdhanBackend {
  /// Replaces every adhan scheduled before.
  Future<void> schedule(List<AdhanAlarm> alarms);

  /// Plays [alarm] now, as it would at its time.
  Future<void> test(AdhanAlarm alarm);

  Future<void> stop();

  /// Lets the user add a sound file, which is copied into the app. Null when
  /// cancelled.
  Future<({String uri, String name})?> pickSound();

  /// Whether this build carries the reciter's adhan.
  Future<bool> hasReciter();

  /// Whether this build has his voice for the floating reminder's phrases.
  Future<bool> hasDhikrVoice();

  /// Whether the phone is on silent or vibrate, where an alert that follows it
  /// is not heard.
  Future<bool> phoneSilent();

  /// The permissions not given yet.
  Future<Set<AdhanPermission>> missing();

  Future<void> request(AdhanPermission permission);
}

class ChannelAdhanBackend implements AdhanBackend {
  const ChannelAdhanBackend();

  static const MethodChannel _channel = MethodChannel('wanas/adhan');

  Future<T?> _call<T>(String method, [Object? argument]) async {
    try {
      return await _channel.invokeMethod<T>(method, argument);
    } on MissingPluginException {
      // Tests and platforms without the Android side.
      return null;
    } on PlatformException {
      return null;
    }
  }

  @override
  Future<void> schedule(List<AdhanAlarm> alarms) =>
      _call<void>('schedule', [for (final a in alarms) a.toJson()]);

  @override
  Future<void> test(AdhanAlarm alarm) => _call<void>('test', alarm.toJson());

  @override
  Future<void> stop() => _call<void>('stop');

  @override
  Future<({String uri, String name})?> pickSound() async {
    final picked = await _call<Map<Object?, Object?>>('pickSound');
    if (picked == null) return null;
    return (uri: picked['uri']! as String, name: picked['name']! as String);
  }

  @override
  Future<bool> hasReciter() async => await _call<bool>('hasReciter') ?? false;

  @override
  Future<bool> phoneSilent() async => await _call<bool>('phoneSilent') ?? false;

  @override
  Future<bool> hasDhikrVoice() async =>
      await _call<bool>('hasDhikrVoice') ?? false;

  @override
  Future<Set<AdhanPermission>> missing() async {
    final names = await _call<List<Object?>>('missing') ?? const [];
    return {
      for (final p in AdhanPermission.values)
        if (names.contains(p.name)) p,
    };
  }

  @override
  Future<void> request(AdhanPermission permission) =>
      _call<void>('request', permission.name);
}

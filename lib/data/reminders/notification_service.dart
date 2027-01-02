/// Schedules local reminder notifications via `flutter_local_notifications`.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../core/platform.dart';
import '../app_settings.dart';
import '../prayer/prayer_kind.dart';
import '../companion.dart';
import '../user_store.dart';
import 'adhan_backend.dart';
import 'reminder_plan.dart';
import 'reminder_settings.dart';

const String _smallIcon = 'ic_stat_wanas';

const Map<ReminderChannel, AndroidNotificationChannel> _androidChannels =
    <ReminderChannel, AndroidNotificationChannel>{
      ReminderChannel.adhkar: AndroidNotificationChannel(
        'wanas_adhkar',
        'الأذكار',
        description: 'أذكار الصباح والمساء والنوم وبعد الصلاة',
        importance: Importance.defaultImportance,
      ),
      ReminderChannel.custom: AndroidNotificationChannel(
        'wanas_custom',
        'تذكيرات مخصصة',
        description: 'التذكيرات الشخصية وتذكيرات الأوراد',
        importance: Importance.defaultImportance,
      ),
    };

/// Thin abstraction over the local notifications plugin so tests can fake it.
abstract class NotificationBackend {
  Future<bool> initialize({required void Function(String? payload) onTap});

  Future<String?> launchPayload();

  Future<bool> areNotificationsEnabled();

  Future<bool> canScheduleExactNotifications();

  Future<bool> requestNotificationsPermission();

  Future<bool> requestExactAlarmsPermission();

  Future<void> cancelAllPending();

  Future<void> schedule(
    PlannedReminder reminder, {
    required AndroidScheduleMode mode,
  });
}

/// Real `flutter_local_notifications` Android implementation.
class FlnNotificationBackend implements NotificationBackend {
  FlnNotificationBackend([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> initialize({
    required void Function(String? payload) onTap,
  }) async {
    const InitializationSettings settings = InitializationSettings(
      android: AndroidInitializationSettings(_smallIcon),
      // Permission is asked when the user turns a reminder on.
      iOS: DarwinInitializationSettings(
        requestAlertPermission: false,
        requestSoundPermission: false,
        requestBadgePermission: false,
      ),
    );
    final bool ok =
        await _plugin.initialize(
          settings: settings,
          onDidReceiveNotificationResponse: (NotificationResponse response) {
            onTap(response.payload);
          },
        ) ??
        false;

    final AndroidFlutterLocalNotificationsPlugin? android = _android;
    if (android != null) {
      // Earlier builds sent the prayer alerts on these channels.
      await android.deleteNotificationChannel(channelId: 'wanas_adhan');
      await android.deleteNotificationChannel(channelId: 'wanas_prayer');
      for (final AndroidNotificationChannel channel
          in _androidChannels.values) {
        await android.createNotificationChannel(channel);
      }
    }
    return ok;
  }

  @override
  Future<String?> launchPayload() async {
    final NotificationAppLaunchDetails? details = await _plugin
        .getNotificationAppLaunchDetails();
    if (details?.didNotificationLaunchApp != true) return null;
    return details?.notificationResponse?.payload;
  }

  IOSFlutterLocalNotificationsPlugin? get _ios => _plugin
      .resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> areNotificationsEnabled() async => isIos
      ? (await _ios?.checkPermissions())?.isEnabled ?? false
      : await _android?.areNotificationsEnabled() ?? false;

  @override
  Future<bool> canScheduleExactNotifications() async =>
      // iOS delivers on time and has nothing to ask for.
      isIos || (await _android?.canScheduleExactNotifications() ?? false);

  @override
  Future<bool> requestNotificationsPermission() async => isIos
      ? await _ios?.requestPermissions(alert: true, sound: true) ?? false
      : await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<bool> requestExactAlarmsPermission() async =>
      isIos || (await _android?.requestExactAlarmsPermission() ?? false);

  @override
  Future<void> cancelAllPending() => _plugin.cancelAllPendingNotifications();

  @override
  Future<void> schedule(
    PlannedReminder reminder, {
    required AndroidScheduleMode mode,
  }) {
    final tz.TZDateTime when = tz.TZDateTime.from(reminder.at.toUtc(), tz.UTC);
    return _plugin.zonedSchedule(
      id: reminder.id,
      scheduledDate: when,
      notificationDetails: NotificationDetails(
        // The prayer channels exist on iOS only: Android plays those itself.
        android: _androidChannels.containsKey(reminder.channel)
            ? _detailsFor(reminder.channel, discreet: reminder.discreet)
            : null,
        iOS: DarwinNotificationDetails(
          // Clips in ios/Runner, under the 30 seconds iOS allows.
          sound: switch (reminder.event) {
            AlertEvent.adhan => 'adhan.caf',
            AlertEvent.iqama => 'iqama.caf',
            _ => null,
          },
        ),
      ),
      androidScheduleMode: mode,
      title: reminder.title,
      body: reminder.body,
      payload: reminder.payload,
    );
  }

  AndroidNotificationDetails _detailsFor(
    ReminderChannel channel, {
    bool discreet = false,
  }) {
    final AndroidNotificationChannel spec = _androidChannels[channel]!;
    return AndroidNotificationDetails(
      spec.id,
      spec.name,
      channelDescription: spec.description,
      icon: _smallIcon,
      importance: spec.importance,
      priority: switch (channel) {
        // Delivered by the adhan player, never by this plugin.
        ReminderChannel.adhan || ReminderChannel.prayer => Priority.high,
        ReminderChannel.adhkar ||
        ReminderChannel.custom => Priority.defaultPriority,
      },
      category: AndroidNotificationCategory.reminder,
      // Its words stay off the lock screen.
      visibility: discreet ? NotificationVisibility.private : null,
    );
  }
}

/// Manages local notification permissions, tap payloads, and serialized
/// rescheduling for the user's reminder settings.
class NotificationService {
  NotificationService({
    required UserStore user,
    NotificationBackend? backend,
    this.adhan = const ChannelAdhanBackend(),
    DateTime Function()? clock,
    this.onTap,
  }) : _user = user,
       _backend = backend ?? FlnNotificationBackend(),
       _clock = clock ?? DateTime.now;

  final UserStore _user;
  final NotificationBackend _backend;

  /// Plays the prayer alerts; every other reminder is an ordinary notification.
  final AdhanBackend adhan;
  final DateTime Function() _clock;

  /// Optional callback invoked when a notification is tapped (including the
  /// tap that launched the app).
  final void Function(String payload)? onTap;

  /// Latest non-empty notification payload tapped by the user, including a
  /// tap that launched the app.
  final ValueNotifier<String?> tappedPayload = ValueNotifier<String?>(null);

  /// What is pending on the device, so an unchanged plan is not sent again:
  /// every send rewrites the plugin's whole store. Empty after a restart.
  Map<String, DateTime>? _scheduled;
  AndroidScheduleMode? _scheduledMode;

  bool _initialized = false;
  Future<void>? _running;
  bool _rerunRequested = false;

  bool get isInitialized => _initialized;

  void _handleTap(String? payload) {
    if (payload == null || payload.isEmpty) return;
    if (tappedPayload.value == payload) {
      tappedPayload.value = null;
    }
    tappedPayload.value = payload;
    onTap?.call(payload);
  }

  /// Initializes the plugin and captures any launch notification tap.
  /// Never throws on plugin failure.
  Future<bool> init() async {
    if (_initialized) return true;
    try {
      await _backend.initialize(onTap: _handleTap);
      _initialized = true;
      final String? launch = await _backend.launchPayload();
      _handleTap(launch);
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasNotificationPermission() async {
    try {
      return await _backend.areNotificationsEnabled();
    } catch (_) {
      return false;
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    try {
      return await _backend.canScheduleExactNotifications();
    } catch (_) {
      return false;
    }
  }

  /// Opens the system page where exact alarms are allowed.
  Future<bool> requestExactAlarms() async {
    try {
      return await _backend.requestExactAlarmsPermission();
    } catch (_) {
      return false;
    }
  }

  /// Requests notification permission first, then exact alarm permission.
  Future<bool> requestPermissions() async {
    try {
      final bool granted = await _backend.requestNotificationsPermission();
      if (granted) {
        final bool exact = await _backend.canScheduleExactNotifications();
        if (!exact) {
          await _backend.requestExactAlarmsPermission();
        }
      }
      return granted;
    } catch (_) {
      return false;
    }
  }

  /// Cancels all pending notifications and schedules the latest plan.
  /// Overlapping calls are serialized and coalesced so they never interleave.
  Future<void> reschedule() {
    if (_running != null) {
      _rerunRequested = true;
      return _running!;
    }
    _running = _runRescheduleLoop();
    return _running!;
  }

  Future<void> _runRescheduleLoop() async {
    try {
      do {
        _rerunRequested = false;
        await _rescheduleOnce();
      } while (_rerunRequested);
    } finally {
      _running = null;
    }
  }

  Future<void> _rescheduleOnce() async {
    if (!_initialized) return;
    try {
      final DateTime now = _clock();
      final ReminderSettings settings = _user.reminders;
      final prayer = _user.prayerConfig;

      var plan = const <PlannedReminder>[];
      final excuseStarted = _user.excuseStarted;
      if (settings.anyOn || excuseStarted != null) {
        final List<Wird> wirds = await _user.wirds(now);
        plan = planReminders(
          settings: settings,
          prayer: prayer,
          wirdTitles: {for (final Wird w in wirds) w.id: w.label},
          now: now,
          excused: _user.excused,
          done: isIos ? await _user.checkedItems(now) : const {},
          followDays: isIos ? 2 : null,
          limit: isIos ? kIosPendingLimit : kMaxPlannedReminders,
          hijriOffset: _user.hijriOffset,
          excuse: excuseStarted == null
              ? null
              : (start: excuseStarted, days: _user.excuseDays),
        );
      }
      final AndroidScheduleMode mode =
          !await _backend.canScheduleExactNotifications()
          ? AndroidScheduleMode.inexactAllowWhileIdle
          : settings.alarmClock
          ? AndroidScheduleMode.alarmClock
          : AndroidScheduleMode.exactAllowWhileIdle;
      // On iOS every reminder, the adhan too, is an ordinary notification.
      final List<AdhanAlarm> adhans = [
        for (final PlannedReminder i
            in isIos ? const <PlannedReminder>[] : plan)
          if (i.prayer case final kind?)
            adhanAlarm(
              settings,
              kind,
              event: i.event!,
              at: i.at,
              title: i.title,
              body: i.body,
            )
          else if (i.unless case final unless?)
            AdhanAlarm(
              at: i.at,
              prayer: '',
              event: 'nudge',
              title: i.title,
              body: i.body,
              popup: false,
              ringInSilent: false,
              ringInDnd: false,
              alarmClock: settings.alarmClock,
              unless: unless,
              link: i.payload,
            ),
      ];
      final Map<String, DateTime> next = {
        for (final PlannedReminder i in plan)
          '${i.id} ${i.at.toIso8601String()} ${i.channel.name} '
                  '${i.title} ${i.body} ${i.payload}':
              i.at,
        for (final AdhanAlarm a in adhans) '${a.toJson()}': a.at,
      };
      if (_scheduled case final sent? when mode == _scheduledMode) {
        final Set<String> pending = {
          for (final MapEntry(:key, :value) in sent.entries)
            if (value.isAfter(now)) key,
        };
        if (setEquals(pending, next.keys.toSet())) return;
      }

      _scheduled = null;
      await _backend.cancelAllPending();
      var complete = true;

      try {
        await adhan.schedule(adhans);
      } catch (_) {
        complete = false;
      }
      for (final PlannedReminder item in plan) {
        if (!isIos && (item.prayer != null || item.unless != null)) continue;
        try {
          await _backend.schedule(item, mode: mode);
        } catch (_) {
          // One refused reminder, such as one that just passed, must not stop
          // the rest. The next run sends the plan again.
          complete = false;
        }
      }
      if (complete) {
        _scheduled = next;
        _scheduledMode = mode;
      }
      await _user.logPlan([
        // A follow-up is only shown when its task is still open.
        for (final PlannedReminder i in plan.where((i) => i.unless == null))
          LoggedNotification(
            at: i.at,
            title: i.title,
            body: i.body,
            payload: i.payload,
          ),
      ], now);
    } catch (_) {
      // Plugin failures must not crash the app.
    }
  }

  void dispose() {
    tappedPayload.dispose();
  }
}

/// The sound the app actually plays for this prayer and event.
///
/// The general adhan voice applies to the adhan event of every prayer that has
/// no voice of its own, except Fajr, which keeps its own default. The general
/// iqama sound applies to the iqama event of every prayer that has no iqama
/// sound of its own. An explicit per-prayer choice of the app default stays
/// the app default instead of following the general voice.
String? _resolvedSound(
  ReminderSettings settings,
  PrayerKind kind,
  AlertEvent event,
  AlertStyle style,
) {
  final String? own = style.sound == kAppDefaultSound ? null : style.sound;
  if (event == AlertEvent.before) return own;
  if (event == AlertEvent.iqama) {
    if (style.sound == null) {
      final String? general = settings.iqamaVoice;
      return general == kAppDefaultSound ? null : general;
    }
    return own;
  }
  // A null here means either follow general or the explicit default, which
  // both resolve to the app default for Fajr.
  if (kind == PrayerKind.fajr) return own;
  if (style.sound == null) {
    final String? general = settings.adhanVoice;
    return general == kAppDefaultSound ? null : general;
  }
  return own;
}

/// The [event] alert of [kind] as the user set it up.
AdhanAlarm adhanAlarm(
  ReminderSettings settings,
  PrayerKind kind, {
  required AlertEvent event,
  required DateTime at,
  required String title,
  required String body,
}) {
  final PrayerAlert alert = settings.alert(kind);
  final AlertStyle style = alert.style(event);
  return AdhanAlarm(
    at: at,
    prayer: kind.name,
    event: event.name,
    title: title,
    body: body,
    popup: style.popup,
    questions: kind == PrayerKind.fajr && event == AlertEvent.adhan
        ? settings.fajrQuestions
        : 0,
    ringInSilent: style.ringInSilent,
    ringInDnd: style.ringInDnd,
    sound: _resolvedSound(settings, kind, event, style),
    // The short notice before the adhan keeps the phone's own volume.
    volume: event == AlertEvent.before
        ? null
        : (alert.volume ?? settings.adhanVolume),
    stopOnVolume: settings.stopOnVolume,
  );
}

/// Builds the deterministic list of upcoming local notifications from the
/// user's reminder settings, prayer configuration, and wirds.
library;

import '../../core/dates.dart';
import '../companion.dart';
import '../fasting.dart';
import '../prayer/prayer_calculator.dart';
import '../prayer/prayer_config.dart';
import '../prayer/prayer_kind.dart';
import 'reminder_settings.dart';

/// Maximum scheduled reminders kept at once (Android caps apps at 500 alarms).
const int kMaxPlannedReminders = 450;

/// iOS keeps only this many pending notifications.
const int kIosPendingLimit = 64;

/// Notification channel category for a planned reminder.
enum ReminderChannel { adhan, prayer, adhkar, custom }

/// One concrete local notification to schedule on the device.
class PlannedReminder {
  const PlannedReminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.channel,
    required this.payload,
    this.prayer,
    this.event,
    this.unless,
    this.discreet = false,
  });

  /// Kept off the lock screen, such as the days of excuse.
  final bool discreet;

  /// Set on a follow-up: the checklist item that silences it once ticked. The
  /// app's Android code looks at the moment it is due.
  final String? unless;

  /// Set on the three prayer alerts, which the adhan player delivers.
  final PrayerKind? prayer;
  final AlertEvent? event;

  final int id;

  /// Local wall-clock instant when the notification should fire.
  final DateTime at;
  final String title;
  final String body;
  final ReminderChannel channel;
  final String payload;
}

const int _slotsPerDay = 2000;
const int _slotSleep = 32;
const int _slotFast = 34;
const int _slotExcuse = 36;

/// The evening before a fast, when the reminder is due.
const int _fastReminderHour = 21;
const int _slotAskBase = 40;
const int _slotMorningAgain = 1000;
const int _slotEveningAgain = 1100;

/// Sunrise and sunset adhkar start this long after the sun.
const int _afterSun = 15;

/// Evening reminders stop here; morning ones stop at Dhuhr.
const int _eveningEnd = 23 * 60;
const int _slotRenewal = 99;
const int _slotCustomBase = 100;

int _dayIndex(DateTime localDay) => DateTime.utc(
  localDay.year,
  localDay.month,
  localDay.day,
).difference(DateTime.utc(1970, 1, 1)).inDays;

int _reminderId(DateTime localDay, int slot) =>
    _dayIndex(localDay) * _slotsPerDay + slot;

String _arabicMinutes(int minutes) => minutes <= 10
    ? '${arabicDigits(minutes)} دقائق'
    : '${arabicDigits(minutes)} دقيقة';

/// Computes all upcoming reminders for [days] local calendar days starting at
/// [now], sorted chronologically and capped at [kMaxPlannedReminders].
///
/// Only instants strictly after [now] are included. If at least one reminder
/// is scheduled, a final renewal notice is placed at 12:00 after the last
/// scheduled reminder so the user is prompted to reopen the app before alarms
/// run out.
List<PlannedReminder> planReminders({
  required ReminderSettings settings,
  required PrayerConfig prayer,
  required Map<int, String> wirdTitles,
  required DateTime now,
  bool Function(DateTime day)? excused,
  int days = 14,
  Set<String> done = const {},
  int? followDays,
  int limit = kMaxPlannedReminders,
  int hijriOffset = 0,
  ({DateTime start, int days})? excuse,
}) {
  if (days <= 0 || (!settings.anyOn && excuse == null)) {
    return const <PlannedReminder>[];
  }

  final DateTime localNow = now.toLocal();
  final List<PlannedReminder> planned = <PlannedReminder>[];

  final DateTime today = DateTime(localNow.year, localNow.month, localNow.day);
  // Where nothing runs as a follow-up falls due, today's finished tasks are
  // left out here, and only the first days get follow-ups at all.
  final DateTime followUntil = DateTime(
    today.year,
    today.month,
    today.day + (followDays ?? days),
  );

  void addIfFuture(PlannedReminder item) {
    if (!item.at.isAfter(localNow)) return;
    if (item.unless case final unless?) {
      if (!item.at.isBefore(followUntil)) return;
      final day = DateTime(item.at.year, item.at.month, item.at.day);
      if (day == today && done.contains(unless)) return;
    }
    planned.add(item);
  }

  for (int dayOffset = 0; dayOffset < days; dayOffset++) {
    final DateTime day = DateTime(
      localNow.year,
      localNow.month,
      localNow.day + dayOffset,
    );
    final PrayerDay prayerDay = prayerDayFor(prayer, day);

    for (int i = 0; i < kAdhanPrayers.length; i++) {
      final PrayerKind kind = kAdhanPrayers[i];
      final PrayerAlert alert = settings.alert(kind);
      final DateTime adhanAt = prayerDay.times[kind]!.toLocal();
      final String name = kind.arabicName;
      final int prayerSlotBase = 1 + i * 4;

      if (alert.beforeMinutes > 0) {
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, prayerSlotBase),
            at: adhanAt.subtract(Duration(minutes: alert.beforeMinutes)),
            title: 'اقتربت صلاة $name',
            body: 'متبقي ${_arabicMinutes(alert.beforeMinutes)} على أذان $name',
            channel: ReminderChannel.prayer,
            payload: 'prayer',
            prayer: kind,
            event: AlertEvent.before,
          ),
        );
      }

      if (alert.adhan) {
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, prayerSlotBase + 1),
            at: adhanAt,
            title: 'حان الآن أذان $name',
            body: 'بتوقيت ${prayer.place.name}',
            channel: ReminderChannel.adhan,
            payload: 'prayer',
            prayer: kind,
            event: AlertEvent.adhan,
          ),
        );
      }

      final int iqamaMinutes = settings.effectiveIqamaMinutes(kind);
      if (iqamaMinutes > 0) {
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, prayerSlotBase + 2),
            at: adhanAt.add(Duration(minutes: iqamaMinutes)),
            title: 'إقامة صلاة $name',
            body: 'بعد ${_arabicMinutes(iqamaMinutes)} من أذان $name',
            channel: ReminderChannel.prayer,
            payload: 'prayer',
            prayer: kind,
            event: AlertEvent.iqama,
          ),
        );
      }

      if (settings.askAfterPrayer && !(excused?.call(day) ?? false)) {
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, _slotAskBase + i),
            at: adhanAt.add(const Duration(minutes: kAskAfterMinutes)),
            title: 'صليت $name؟',
            body: 'سجّل صلاتك، أو أخبرني ما الذي منعك.',
            channel: ReminderChannel.prayer,
            payload: 'followup:${kind.name}:${formatLocalDay(day)}',
            unless: 'prayer:${kind.name}',
          ),
        );
      }

      if (settings.afterPrayerOn) {
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, prayerSlotBase + 3),
            at: adhanAt.add(Duration(minutes: settings.afterPrayerMinutes)),
            title: 'أذكار بعد صلاة $name',
            body: 'وقت أذكار ما بعد الصلاة',
            channel: ReminderChannel.adhkar,
            payload: 'adhkar:after_prayer',
          ),
        );
      }
    }

    int minuteOf(DateTime at) => at.hour * 60 + at.minute;
    void nudge(
      AdhkarNudge when, {
      required int auto,
      required int end,
      required int slot,
      required String id,
      required String title,
    }) {
      if (!when.on) return;
      final first = when.start ?? auto;
      final minutes = when.times.isNotEmpty
          ? when.times
          : [
              first,
              if (when.every > 0)
                for (var m = first + when.every; m < end; m += when.every) m,
            ];
      for (var k = 0; k < minutes.length; k++) {
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, slot + k),
            at: DateTime(day.year, day.month, day.day, 0, minutes[k]),
            title: title,
            body: k == 0 ? 'وقتها الآن' : 'لم تقرأها بعد',
            channel: ReminderChannel.adhkar,
            payload: id,
            unless: id,
          ),
        );
      }
    }

    nudge(
      settings.morning,
      auto:
          minuteOf(prayerDay.times[PrayerKind.sunrise]!.toLocal()) + _afterSun,
      end: minuteOf(prayerDay.times[PrayerKind.dhuhr]!.toLocal()),
      slot: _slotMorningAgain,
      id: 'adhkar:morning',
      title: 'أذكار الصباح',
    );
    nudge(
      settings.evening,
      auto:
          minuteOf(prayerDay.times[PrayerKind.maghrib]!.toLocal()) + _afterSun,
      end: _eveningEnd,
      slot: _slotEveningAgain,
      id: 'adhkar:evening',
      title: 'أذكار المساء',
    );

    final tomorrow = DateTime(day.year, day.month, day.day + 1);
    final fasts = fastsOn(
      tomorrow,
      offset: hijriOffset,
    ).where(settings.fasting.contains);
    if (fasts.isNotEmpty) {
      addIfFuture(
        PlannedReminder(
          id: _reminderId(day, _slotFast),
          at: DateTime(day.year, day.month, day.day, _fastReminderHour),
          title: 'غدًا صيام ${fasts.first.arabicName}',
          body: 'انوِ الصيام، ولا تنسَ السحور.',
          channel: ReminderChannel.custom,
          payload: 'fasting',
        ),
      );
    }

    if (settings.sleep.on) {
      addIfFuture(
        PlannedReminder(
          id: _reminderId(day, _slotSleep),
          at: DateTime(
            day.year,
            day.month,
            day.day,
            settings.sleep.hour,
            settings.sleep.minute,
          ),
          title: 'أذكار النوم',
          body: 'اختم يومك بأذكار النوم',
          channel: ReminderChannel.adhkar,
          payload: 'adhkar:before_sleep',
        ),
      );
    }

    for (final CustomReminder custom in settings.custom) {
      if (!custom.on || !custom.weekdays.contains(day.weekday)) continue;
      final DateTime customAt = DateTime(
        day.year,
        day.month,
        day.day,
        custom.minutes ~/ 60,
        custom.minutes % 60,
      );
      final int slot = _slotCustomBase + custom.id;
      if (custom.wirdId != null) {
        final String? wirdTitle = wirdTitles[custom.wirdId];
        if (wirdTitle == null) continue;
        final String trimmed = custom.title.trim();
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, slot),
            at: customAt,
            title: trimmed.isEmpty ? wirdTitle : trimmed,
            body: 'وِردك: $wirdTitle',
            channel: ReminderChannel.custom,
            payload: 'wird:${custom.wirdId}',
          ),
        );
      } else {
        addIfFuture(
          PlannedReminder(
            id: _reminderId(day, slot),
            at: customAt,
            title: custom.title,
            body: 'تذكير من ونس المسلم',
            channel: ReminderChannel.custom,
            payload: 'custom:${custom.id}',
          ),
        );
      }
    }
  }

  // The day before the excuse is due to end, then each day it may, until she
  // says it has.
  if (excuse case (:final start, :final days)) {
    DateTime on(int offset, int hour) =>
        DateTime(start.year, start.month, start.day + days - 1 + offset, hour);
    for (var k = -1; k < 7; k++) {
      final at = on(k, k < 0 ? 18 : 10);
      addIfFuture(
        PlannedReminder(
          id: _reminderId(DateTime(at.year, at.month, at.day), _slotExcuse),
          at: at,
          title: 'تذكير خاص',
          body: k < 0
              ? 'غدًا موعدك المتوقع. جهّزي ما تحتاجين إليه.'
              : 'هل انتهى العذر؟',
          channel: ReminderChannel.custom,
          payload: 'tahara',
          discreet: true,
        ),
      );
    }
  }

  if (planned.isEmpty) return const <PlannedReminder>[];

  planned.sort((a, b) {
    final int byTime = a.at.compareTo(b.at);
    return byTime != 0 ? byTime : a.id.compareTo(b.id);
  });

  // Reserve one slot inside the cap for the renewal notice.
  final int maxContent = limit - 1;
  final List<PlannedReminder> kept = planned.length > maxContent
      ? planned.sublist(0, maxContent)
      : planned;

  final DateTime lastAt = kept.last.at;
  final DateTime sameDayNoon = DateTime(
    lastAt.year,
    lastAt.month,
    lastAt.day,
    12,
  );
  final DateTime renewalAt = sameDayNoon.isAfter(lastAt)
      ? sameDayNoon
      : DateTime(lastAt.year, lastAt.month, lastAt.day + 1, 12);

  kept.add(
    PlannedReminder(
      id: _reminderId(
        DateTime(renewalAt.year, renewalAt.month, renewalAt.day),
        _slotRenewal,
      ),
      at: renewalAt,
      title: 'افتح ونس المسلم لتستمر التنبيهات',
      body: 'تُجدَّد مواقيت التنبيهات تلقائياً عند فتح التطبيق.',
      channel: ReminderChannel.custom,
      payload: 'renewal',
    ),
  );

  return kept;
}

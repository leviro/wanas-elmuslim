/// Hands the home screen widgets the coming prayer times. They draw from this
/// while the app is closed, so it covers a month.
library;

import 'dart:convert';

import 'package:flutter/services.dart';

import '../core/dates.dart';
import '../core/hijri.dart';
import '../data/app_settings.dart';
import '../data/checklist.dart';
import '../data/companion.dart';
import '../data/prayer/prayer_calculator.dart';
import '../data/prayer/prayer_kind.dart';
import '../data/reminders/reminder_settings.dart';
import '../data/tasks.dart';
import '../data/user_store.dart';
import '../features/prayer/prayer_format.dart';
import '../theme/sky.dart';

const MethodChannel _channel = MethodChannel('wanas/widgets');

const int _days = 30;

/// The JSON read by `widgets/Schedule.kt`.
String widgetSchedule(
  UserStore user,
  DateTime now, {
  Map<String, Object> tasks = const {},
}) {
  final config = user.prayerConfig;
  final reminders = user.reminders;
  // The user's iqama for this prayer, else the app's usual one.
  DateTime iqama(PrayerKind kind, DateTime adhan) {
    final minutes = reminders.effectiveIqamaMinutes(kind);
    return adhan.add(
      Duration(
        minutes: minutes > 0 ? minutes : reminders.plannedIqamaMinutes(kind),
      ),
    );
  }

  final days = <Map<String, Object>>[];
  final skies = <Map<String, Object>>[];
  // Yesterday too: its evening sky is still up after midnight.
  for (var offset = -1; offset < _days; offset++) {
    final day = prayerDayFor(
      config,
      DateTime(now.year, now.month, now.day + offset),
    );
    final hijri = HijriDate.of(day.date, offset: user.hijriOffset);
    final weekday = formatArabicDate(day.date).split('،').first;
    days.add({
      'day': formatLocalDay(day.date),
      'date': '$weekday ${arabicDigits(hijri.day)} ${hijri.monthName}',
      'prayers': [
        for (final kind in PrayerKind.values)
          if (kind != PrayerKind.sunrise)
            {
              'name': kind.arabicName,
              'time': formatPrayerTime(day.times[kind]!),
              'at': day.times[kind]!.millisecondsSinceEpoch,
              'iqamaTime': formatPrayerTime(iqama(kind, day.times[kind]!)),
              'iqama': iqama(kind, day.times[kind]!).millisecondsSinceEpoch,
            },
      ],
    });
    // The moments `Sky.at` changes its answer.
    DateTime time(PrayerKind kind) => day.times[kind]!;
    for (final change in [
      time(PrayerKind.fajr),
      time(PrayerKind.sunrise),
      time(PrayerKind.sunrise).add(const Duration(minutes: 80)),
      time(PrayerKind.asr),
      time(PrayerKind.maghrib).subtract(const Duration(minutes: 30)),
      time(PrayerKind.maghrib).add(const Duration(minutes: 30)),
    ]) {
      skies.add({
        'at': change.millisecondsSinceEpoch,
        'sky': Sky.at(change.add(const Duration(seconds: 1)), day).name,
      });
    }
  }
  return jsonEncode({
    'city': config.place.name,
    'notice': user.prayerNotice,
    'days': days,
    'skies': skies,
    'tasks': tasks,
  });
}

/// A week of to-do lists for the tasks widget, by `yyyy-mm-dd`. [done] is what
/// the app already knows about today; the widget adds later ticks itself.
Future<Map<String, Object>> widgetTasks(UserStore user, DateTime now) async {
  final config = user.prayerConfig;
  final today = logicalDay(config, now);
  final days = <String, Object>{};
  // The hadith moves on only as days are ticked, so the week shows today's.
  final nawawi = await user.dueNawawi(today);
  for (var offset = 0; offset < 7; offset++) {
    final day = DateTime(today.year, today.month, today.day + offset);
    final prayerDay = prayerDayFor(config, day);
    final wirds = await user.wirds(day);
    final items = dailyChecklist(
      tasks: user.tasks,
      excused: user.excused(day),
      wirds: wirds,
      reminders: user.reminders,
      day: day,
      nawawi: nawawi,
    );
    final done = offset == 0
        ? await doneTasks(user, items, wirds, day)
        : const <String>{};
    days[formatLocalDay(day)] = [
      for (final item in items)
        {
          'id': item.id,
          'title': item.title,
          if (taskAvailableAtForDay(item.id, prayerDay) case final at?) ...{
            'availableAt': at.millisecondsSinceEpoch,
            'availableTime': formatPrayerTime(at),
          },
          // A tick can be undone on the widget; a reached goal cannot.
          if (item.wirdId != null && done.contains(item.id)) 'done': true,
        },
    ];
  }
  return days;
}

Future<void> syncWidgets(UserStore user, DateTime now) async {
  try {
    final tasks = await widgetTasks(user, now);
    await _channel.invokeMethod<void>(
      'update',
      widgetSchedule(user, now, tasks: tasks),
    );
  } on MissingPluginException {
    // Tests and platforms without the Android widgets.
  }
}

/// Whether this phone places a widget when the app asks it to.
Future<bool> canPinWidgets() => _ask('canPin');

/// Asks the launcher to place a widget: `prayer`, `next` or `links`.
Future<bool> pinWidget(String kind) => _ask('pin', kind);

Future<bool> _ask(String method, [String? argument]) async {
  try {
    return await _channel.invokeMethod<bool>(method, argument) ?? false;
  } on PlatformException {
    return false;
  } on MissingPluginException {
    return false;
  }
}

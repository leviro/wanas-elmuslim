import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/platform.dart';
import '../../data/app_settings.dart';
import '../../data/companion.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../data/reminders/adhan_voices.dart';
import '../../data/reminders/notification_service.dart';
import '../../data/reminders/reminder_settings.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';
import '../settings/permissions.dart';
import '../prayer/adhan_voice_sheet.dart';
import '../prayer/prayer_alert_screen.dart';
import '../prayer/prayer_format.dart';
import '../../widgets/async_states.dart';

const List<int> _afterPrayerOptions = <int>[5, 10, 15, 20, 30];

/// Weekdays in Saturday-first order, matching Arabic calendar convention.
const List<(int weekday, String label)> _weekdays = <(int, String)>[
  (DateTime.saturday, 'السبت'),
  (DateTime.sunday, 'الأحد'),
  (DateTime.monday, 'الإثنين'),
  (DateTime.tuesday, 'الثلاثاء'),
  (DateTime.wednesday, 'الأربعاء'),
  (DateTime.thursday, 'الخميس'),
  (DateTime.friday, 'الجمعة'),
];

/// One line on when an adhkar reminder comes.
String _nudgeSummary(AdhkarNudge nudge, String sun) {
  if (nudge.times.isNotEmpty) {
    return 'في ${nudge.times.map(_formatMinutesOfDay).join(' و')}';
  }
  final first = nudge.start == null ? sun : _formatMinutesOfDay(nudge.start!);
  return '$first، ${_everyLabel(nudge.every)}';
}

String _everyLabel(int minutes) => switch (minutes) {
  0 => 'مرة واحدة',
  30 => 'كل نصف ساعة حتى تقرأها',
  60 => 'كل ساعة حتى تقرأها',
  120 => 'كل ساعتين حتى تقرأها',
  _ => 'كل ${arabicDigits(minutes)} دقيقة حتى تقرأها',
};

String _formatMinutesOfDay(int minutes) =>
    formatPrayerTime(DateTime(2026, 1, 1, minutes ~/ 60, minutes % 60));

String _minutesLabel(int minutes) {
  if (minutes <= 0) return 'متوقف';
  return minutes <= 10
      ? '${arabicDigits(minutes)} دقائق'
      : '${arabicDigits(minutes)} دقيقة';
}

String _weekdaysSummary(Set<int> selected) {
  if (selected.length == 7) return 'يومياً';
  final List<String> names = <String>[
    for (final (int day, String label) in _weekdays)
      if (selected.contains(day)) label,
  ];
  return names.join('، ');
}

class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen>
    with WidgetsBindingObserver {
  bool _permissionMissing = false;
  bool _exactMissing = false;
  bool _checkedPermission = false;
  bool _reciter = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedPermission) {
      _checkedPermission = true;
      unawaited(_refreshPermission());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshPermission());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refreshPermission() async {
    final NotificationService? notifications = AppScope.of(
      context,
    ).notifications;
    if (notifications == null) return;
    final bool enabled = await notifications.hasNotificationPermission();
    final bool exact = await notifications.canScheduleExactAlarms();
    if (!mounted) return;
    setState(() {
      _permissionMissing = !enabled;
      _exactMissing = !exact;
    });
    unawaited(_refreshReciter(notifications));
  }

  Future<void> _refreshReciter(NotificationService notifications) async {
    try {
      final bool reciter = await notifications.adhan.hasReciter();
      if (!mounted || reciter == _reciter) return;
      setState(() => _reciter = reciter);
    } catch (_) {
      // The build may have no reciter recordings.
    }
  }

  Future<void> _requestPermission() async {
    final NotificationService? notifications = AppScope.of(
      context,
    ).notifications;
    if (notifications == null) return;
    final bool granted = await notifications.requestPermissions();
    if (!mounted) return;
    setState(() => _permissionMissing = !granted);
  }

  Future<void> _save(ReminderSettings next, {bool turningOn = false}) async {
    final UserStore user = AppScope.of(context).user;
    if (turningOn && _permissionMissing) {
      await _requestPermission();
      if (!mounted) return;
    }
    await user.setReminders(next);
  }

  Future<void> _updatePrayer(
    ReminderSettings settings,
    PrayerKind kind,
    PrayerAlert alert, {
    required bool turningOn,
  }) {
    final Map<PrayerKind, PrayerAlert> prayers = <PrayerKind, PrayerAlert>{
      ...settings.prayers,
      kind: alert,
    };
    return _save(settings.copyWith(prayers: prayers), turningOn: turningOn);
  }

  Future<void> _setCentralVoice(
    ReminderSettings settings,
    ({String? uri, String? name})? picked,
  ) => _save(settings.copyWith(adhanVoice: () => picked));

  Future<void> _setCentralIqamaVoice(
    ReminderSettings settings,
    ({String? uri, String? name})? picked,
  ) => _save(settings.copyWith(iqamaVoice: () => picked));

  Future<void> _openCentralVoiceSheet(ReminderSettings settings) async {
    final NotificationService? notifications = AppScope.of(
      context,
    ).notifications;
    final VoicePick? picked = await showAdhanVoiceSheet(
      context,
      event: AlertEvent.adhan,
      isFajr: false,
      reciter: _reciter,
      selectedSound: settings.adhanVoice,
      showFile: notifications != null,
      title: 'صوت الأذان العام',
    );
    if (picked == null || !mounted) return;
    switch (picked.kind) {
      case VoicePickKind.followGeneral:
        return;
      case VoicePickKind.appDefault:
        await _setCentralVoice(settings, null);
        return;
      case VoicePickKind.otherDefault:
        await _setCentralVoice(settings, kCc0Adhan);
        return;
      case VoicePickKind.voice:
        final String uri = picked.voice!;
        final voice = kAdhanVoices.firstWhere((v) => v.uri == uri);
        await _setCentralVoice(settings, (uri: voice.uri, name: voice.name));
        return;
      case VoicePickKind.file:
        if (notifications == null) return;
        final ({String uri, String name})? file = await notifications.adhan
            .pickSound();
        if (file == null || !mounted) return;
        await _setCentralVoice(settings, file);
        return;
    }
  }

  Future<void> _openCentralIqamaVoiceSheet(ReminderSettings settings) async {
    final NotificationService? notifications = AppScope.of(
      context,
    ).notifications;
    final VoicePick? picked = await showAdhanVoiceSheet(
      context,
      event: AlertEvent.iqama,
      isFajr: false,
      reciter: _reciter,
      selectedSound: settings.iqamaVoice,
      showFile: notifications != null,
      title: 'صوت الإقامة العام',
    );
    if (picked == null || !mounted) return;
    switch (picked.kind) {
      case VoicePickKind.followGeneral:
        return;
      case VoicePickKind.appDefault:
        await _setCentralIqamaVoice(settings, null);
        return;
      case VoicePickKind.otherDefault:
        await _setCentralIqamaVoice(settings, kBundledIqama);
        return;
      case VoicePickKind.voice:
        return;
      case VoicePickKind.file:
        if (notifications == null) return;
        final ({String uri, String name})? file = await notifications.adhan
            .pickSound();
        if (file == null || !mounted) return;
        await _setCentralIqamaVoice(settings, file);
        return;
    }
  }

  /// Silent and Do Not Disturb ringing for every prayer's [event] at once.
  List<Widget> _ringSwitches(ReminderSettings settings, AlertEvent event) {
    final String name = event == AlertEvent.adhan ? 'الأذان' : 'الإقامة';
    return [
      SwitchListTile(
        contentPadding: const EdgeInsetsDirectional.only(end: 2),
        title: Text('$name يرن في الوضع الصامت'),
        subtitle: const Text('لكل الصلوات'),
        value: settings.ringsInSilent(event),
        onChanged: (on) =>
            _save(settings.withRinging(event, silent: on), turningOn: on),
      ),
      SwitchListTile(
        contentPadding: const EdgeInsetsDirectional.only(end: 2),
        title: Text('$name يرن في وضع عدم الإزعاج'),
        subtitle: const Text('لكل الصلوات'),
        value: settings.ringsInDnd(event),
        onChanged: (on) =>
            _save(settings.withRinging(event, dnd: on), turningOn: on),
      ),
    ];
  }

  Future<void> _testCentralAdhan(ReminderSettings settings) async {
    final AppScope scope = AppScope.of(context);
    final NotificationService? notifications = scope.notifications;
    if (notifications == null) return;
    // The test plays the general voice and volume, not one prayer's override.
    final PrayerAlert dhuhr = settings.alert(PrayerKind.dhuhr);
    final AlertStyle style = dhuhr.style(AlertEvent.adhan);
    final ReminderSettings preview = settings.copyWith(
      prayers: <PrayerKind, PrayerAlert>{
        ...settings.prayers,
        PrayerKind.dhuhr: dhuhr.copyWith(
          volume: () => null,
          styles: {
            ...dhuhr.styles,
            AlertEvent.adhan: style.copyWith(sound: () => null),
          },
        ),
      },
    );
    await notifications.adhan.test(
      adhanAlarm(
        preview,
        PrayerKind.dhuhr,
        event: AlertEvent.adhan,
        at: scope.clock(),
        title: 'حان الآن أذان الظهر',
        body: 'بتوقيت ${scope.user.prayerConfig.place.name}',
      ),
    );
  }

  Future<void> _testCentralIqama(ReminderSettings settings) async {
    final AppScope scope = AppScope.of(context);
    final NotificationService? notifications = scope.notifications;
    if (notifications == null) return;
    // The test plays the general iqama sound and volume, not one prayer's override.
    final PrayerAlert dhuhr = settings.alert(PrayerKind.dhuhr);
    final AlertStyle style = dhuhr.style(AlertEvent.iqama);
    final int minutes = settings.plannedIqamaMinutes(PrayerKind.dhuhr);
    final ReminderSettings preview = settings.copyWith(
      prayers: <PrayerKind, PrayerAlert>{
        ...settings.prayers,
        PrayerKind.dhuhr: dhuhr.copyWith(
          volume: () => null,
          styles: {
            ...dhuhr.styles,
            AlertEvent.iqama: style.copyWith(sound: () => null),
          },
        ),
      },
    );
    await notifications.adhan.test(
      adhanAlarm(
        preview,
        PrayerKind.dhuhr,
        event: AlertEvent.iqama,
        at: scope.clock(),
        title: 'إقامة صلاة الظهر',
        body: 'بعد أذان الظهر بـ ${_minutesLabel(minutes)}',
      ),
    );
  }

  Future<void> _stopAdhan() async {
    final NotificationService? notifications = AppScope.of(
      context,
    ).notifications;
    if (notifications == null) return;
    await notifications.adhan.stop();
  }

  Future<void> _pickMinutes({
    required String title,
    required int current,
    required List<int> options,
    required Future<void> Function(int selected) onSelected,
  }) async {
    final int? picked = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) =>
          _MinutesPickerSheet(title: title, current: current, options: options),
    );
    if (picked == null || picked == current || !mounted) return;
    await onSelected(picked);
  }

  Future<void> _pickDailyTime({
    required DailyReminder current,
    required Future<void> Function(int minutes) onPicked,
  }) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
    );
    if (picked == null || !mounted) return;
    final int nextMinutes = picked.hour * 60 + picked.minute;
    if (nextMinutes == current.minutes) return;
    await onPicked(nextMinutes);
  }

  Future<void> _addQuickDailyWird(
    ReminderSettings settings,
    List<Wird> wirds,
  ) async {
    Wird? target;
    for (final Wird w in wirds) {
      if (w.period == WirdPeriod.day) {
        target = w;
        break;
      }
    }
    target ??= wirds.isEmpty ? null : wirds.first;

    final int id = await AppScope.of(context).user.nextCustomReminderId();
    if (!mounted) return;
    final CustomReminder reminder = CustomReminder(
      id: id,
      title: 'الورد اليومي',
      minutes: 20 * 60,
      weekdays: const <int>{1, 2, 3, 4, 5, 6, 7},
      wirdId: target?.id,
      on: true,
    );
    await _save(
      settings.copyWith(custom: <CustomReminder>[...settings.custom, reminder]),
      turningOn: true,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('أُضيف تذكير الورد اليومي.')));
  }

  Future<void> _openCustomEditor({
    required ReminderSettings settings,
    required List<Wird> wirds,
    CustomReminder? existing,
  }) async {
    final _CustomReminderResult? result =
        await showDialog<_CustomReminderResult>(
          context: context,
          builder: (_) =>
              _CustomReminderDialog(existing: existing, wirds: wirds),
        );
    if (result == null || !mounted) return;

    if (existing == null) {
      final int id = await AppScope.of(context).user.nextCustomReminderId();
      if (!mounted) return;
      final CustomReminder created = CustomReminder(
        id: id,
        title: result.title,
        minutes: result.minutes,
        weekdays: result.weekdays,
        wirdId: result.wirdId,
        on: true,
      );
      await _save(
        settings.copyWith(
          custom: <CustomReminder>[...settings.custom, created],
        ),
        turningOn: true,
      );
    } else {
      final CustomReminder updated = CustomReminder(
        id: existing.id,
        title: result.title,
        minutes: result.minutes,
        weekdays: result.weekdays,
        wirdId: result.wirdId,
        on: existing.on,
      );
      final List<CustomReminder> list = <CustomReminder>[
        for (final CustomReminder r in settings.custom)
          if (r.id == existing.id) updated else r,
      ];
      await _save(settings.copyWith(custom: list));
    }
  }

  Future<void> _toggleCustom(
    ReminderSettings settings,
    CustomReminder reminder,
    bool on,
  ) {
    final List<CustomReminder> list = <CustomReminder>[
      for (final CustomReminder r in settings.custom)
        if (r.id == reminder.id)
          CustomReminder(
            id: r.id,
            title: r.title,
            minutes: r.minutes,
            weekdays: r.weekdays,
            wirdId: r.wirdId,
            on: on,
          )
        else
          r,
    ];
    return _save(settings.copyWith(custom: list), turningOn: on);
  }

  Future<void> _deleteCustom(
    ReminderSettings settings,
    CustomReminder reminder,
  ) {
    final List<CustomReminder> list = <CustomReminder>[
      for (final CustomReminder r in settings.custom)
        if (r.id != reminder.id) r,
    ];
    return _save(settings.copyWith(custom: list));
  }

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final UserStore user = scope.user;
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme text = theme.textTheme;
    final AppColors extra = AppColors.of(context);

    Widget sectionTitle(String title, IconData icon) =>
        SectionHeader(title: title, icon: icon);

    return Scaffold(
      appBar: AppBar(title: const Text('إعدادات التنبيهات والأذان')),
      body: ListenableBuilder(
        listenable: user,
        builder: (BuildContext context, _) {
          final ReminderSettings settings = user.reminders;
          return FutureBuilder<List<Wird>>(
            future: user.wirds(logicalDay(user.prayerConfig, scope.clock())),
            builder: (BuildContext context, AsyncSnapshot<List<Wird>> snap) {
              final List<Wird> wirds = snap.data ?? const <Wird>[];
              final bool wirdsReady = snap.hasData;
              final Map<int, String> wirdTitles = <int, String>{
                for (final Wird w in wirds) w.id: w.label,
              };
              final String centralVoiceName = voiceDisplayName(
                uri: settings.adhanVoice,
                savedName: settings.adhanVoiceName,
                event: AlertEvent.adhan,
                reciter: _reciter,
              );
              final String centralIqamaVoiceName = voiceDisplayName(
                uri: settings.iqamaVoice,
                savedName: settings.iqamaVoiceName,
                event: AlertEvent.iqama,
                reciter: _reciter,
              );

              return ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  if (_permissionMissing || _exactMissing) ...[
                    PermissionsNotice(
                      message: _permissionMissing
                          ? 'إذن التنبيهات غير مفعّل، فلن تصلك المواقيت والأذكار.'
                          : 'التنبيهات قد تتأخر عن وقتها.',
                      onReturn: _refreshPermission,
                    ),
                    const SizedBox(height: 16),
                  ],
                  // iOS has one way to deliver a reminder, and no say over its
                  // volume.
                  if (isIos) ...[
                    Text(
                      'يصلك الأذان إشعارًا بمقطع أقل من ٣٠ ثانية، ويتبع وضع الصامت في هاتفك.',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    const SizedBox(height: 16),
                  ] else ...[
                    sectionTitle('صوت الأذان', Icons.volume_up_outlined),
                    const SizedBox(height: 12),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(12, 4, 6, 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    'مستوى صوت مخصص',
                                    style: text.titleSmall,
                                  ),
                                ),
                                Switch(
                                  value: settings.adhanVolume != null,
                                  onChanged: (bool on) => _save(
                                    settings.copyWith(
                                      adhanVolume: on ? () => 100 : () => null,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Text(
                                settings.adhanVolume != null
                                    ? 'يرفع صوت المنبه وقت الأذان والإقامة، ثم يعيده كما كان.'
                                    : 'يشتغل الأذان على صوت منبه الهاتف كما هو.',
                                style: text.bodySmall,
                              ),
                            ),
                            if (settings.adhanVolume != null) ...[
                              Row(
                                children: [
                                  Expanded(
                                    child: Slider(
                                      value: settings.adhanVolume!
                                          .clamp(0, 100)
                                          .toDouble(),
                                      min: 0,
                                      max: 100,
                                      divisions: 100,
                                      label: arabicDigits(
                                        settings.adhanVolume!,
                                      ),
                                      onChanged: (double value) => _save(
                                        settings.copyWith(
                                          adhanVolume: () => value.round(),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  SizedBox(
                                    width: 44,
                                    child: Text(
                                      arabicDigits(settings.adhanVolume!),
                                      textAlign: TextAlign.center,
                                      style: text.titleSmall,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            const Divider(height: 16),
                            InkWell(
                              onTap: () =>
                                  unawaited(_openCentralVoiceSheet(settings)),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.record_voice_over_outlined,
                                        size: 20,
                                        color: extra.accent,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'صوت المؤذن',
                                              style: text.labelSmall?.copyWith(
                                                color: extra.muted,
                                              ),
                                            ),
                                            Text(
                                              centralVoiceName,
                                              style: text.bodyMedium,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 20,
                                        color: extra.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.only(top: 4, bottom: 4),
                              child: Text(
                                'يطبّق الصوت العام على أذان كل الصلوات ما عدا الفجر؛ فأذان الفجر له صوته الافتراضي الخاص.',
                                style: text.bodySmall?.copyWith(
                                  color: extra.muted,
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            ..._ringSwitches(settings, AlertEvent.adhan),
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                      ),
                                      onPressed: scope.notifications == null
                                          ? null
                                          : () => unawaited(
                                              _testCentralAdhan(settings),
                                            ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                      ),
                                      label: const Text('تجربة'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                      ),
                                      onPressed: scope.notifications == null
                                          ? null
                                          : () => unawaited(_stopAdhan()),
                                      icon: const Icon(Icons.stop_rounded),
                                      label: const Text('إيقاف'),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                  ],
                  sectionTitle('الإقامة', Icons.mosque_outlined),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 6, 6),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          SwitchListTile(
                            contentPadding: const EdgeInsetsDirectional.only(
                              end: 2,
                            ),
                            title: const Text('الإقامة بعد الأذان'),
                            value: settings.anyIqama,
                            onChanged: (on) =>
                                _save(settings.withIqama(on), turningOn: on),
                          ),
                          if (settings.anyIqama)
                            for (final kind in kAdhanPrayers)
                              _IqamaRow(
                                name: kind.arabicName,
                                minutes: settings.effectiveIqamaMinutes(kind),
                                planned: settings.plannedIqamaMinutes(kind),
                                onChanged: (int mins) => _save(
                                  settings.withIqamaMinutes(kind, mins),
                                ),
                              ),
                          if (!isIos) ...[
                            const Divider(height: 12),
                            ..._ringSwitches(settings, AlertEvent.iqama),
                          ],
                          if (!isIos) ...[
                            const Divider(height: 12),
                            InkWell(
                              onTap: () => unawaited(
                                _openCentralIqamaVoiceSheet(settings),
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    end: 8,
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        Icons.music_note_outlined,
                                        size: 20,
                                        color: extra.accent,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              'صوت الإقامة',
                                              style: text.labelSmall?.copyWith(
                                                color: extra.muted,
                                              ),
                                            ),
                                            Text(
                                              centralIqamaVoiceName,
                                              style: text.bodyMedium,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.keyboard_arrow_down_rounded,
                                        size: 20,
                                        color: extra.muted,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      style: OutlinedButton.styleFrom(
                                        minimumSize: const Size(48, 48),
                                      ),
                                      onPressed: scope.notifications == null
                                          ? null
                                          : () => unawaited(
                                              _testCentralIqama(settings),
                                            ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                      ),
                                      label: const Text('تجربة الإقامة'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  IconButton.outlined(
                                    style: IconButton.styleFrom(
                                      minimumSize: const Size(48, 48),
                                    ),
                                    tooltip: 'إيقاف الإقامة',
                                    onPressed: scope.notifications == null
                                        ? null
                                        : () => unawaited(_stopAdhan()),
                                    icon: const Icon(Icons.stop_rounded),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  if (!isIos) ...[
                    sectionTitle('طريقة التنبيه', Icons.alarm_rounded),
                    const SizedBox(height: 8),
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const <ButtonSegment<bool>>[
                        ButtonSegment<bool>(
                          value: false,
                          label: Text('تنبيه التطبيق'),
                        ),
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('منبّه النظام'),
                        ),
                      ],
                      selected: <bool>{settings.alarmClock},
                      onSelectionChanged: (Set<bool> picked) =>
                          _save(settings.copyWith(alarmClock: picked.single)),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'للأذكار والتذكيرات. تنبيهات الصلاة تُجدول كمنبّه دائماً. '
                      '${settings.alarmClock ? 'يصل في وقته، وتظهر أيقونة المنبه في شريط الحالة.' : 'إشعار عادي. بعض الهواتف تؤخره حتى ساعة.'}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppColors.of(context).muted,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                  sectionTitle('الصلوات', Icons.schedule),
                  const SizedBox(height: 12),
                  Card(
                    child: Column(
                      children: [
                        for (int i = 0; i < kAdhanPrayers.length; i++) ...[
                          if (i > 0) const Divider(height: 1),
                          _PrayerReminderRow(
                            kind: kAdhanPrayers[i],
                            alert: settings.alert(kAdhanPrayers[i]),
                            iqamaMinutes: settings.effectiveIqamaMinutes(
                              kAdhanPrayers[i],
                            ),
                            onToggleAdhan: (bool on) => _updatePrayer(
                              settings,
                              kAdhanPrayers[i],
                              settings
                                  .alert(kAdhanPrayers[i])
                                  .copyWith(adhan: on),
                              turningOn: on,
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) =>
                                    PrayerAlertScreen(kind: kAdhanPrayers[i]),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (!isIos ||
                      settings.prayers.values.any(
                        (PrayerAlert a) => a.hasOwnIqamaMinutes,
                      )) ...[
                    const SizedBox(height: 8),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () => _save(settings.clearSoundOverrides()),
                        child: const Text(
                          'طبّق العام على كل الصلوات',
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 24),
                  if (!isIos) ...[
                    Card(
                      child: SwitchListTile(
                        title: const Text('اسألني «صليت؟»'),
                        subtitle: Text(
                          'إن لم تسجّل الصلاة بعد الأذان بـ ${arabicDigits(kAskAfterMinutes)} دقيقة',
                        ),
                        value: settings.askAfterPrayer,
                        onChanged: (bool on) => _save(
                          settings.copyWith(askAfterPrayer: on),
                          turningOn: on,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Text(
                              'منبه الفجر بالأسئلة',
                              style: text.titleMedium,
                            ),
                            Text(
                              'لا يقف الأذان إلا بعد حل الأسئلة. يبدأ خافتًا، وإن لم تجب عاد بعد ٥ ثم ١٠ ثم ١٥ دقيقة وتوقف.',
                              style: text.bodySmall,
                            ),
                            const SizedBox(height: 8),
                            SegmentedButton<int>(
                              showSelectedIcon: false,
                              segments: [
                                for (final n in kFajrQuestionChoices)
                                  ButtonSegment(
                                    value: n,
                                    label: Text(
                                      n == 0 ? 'بدون' : arabicDigits(n),
                                    ),
                                  ),
                              ],
                              selected: {settings.fajrQuestions},
                              onSelectionChanged: (picked) => _save(
                                settings.copyWith(fajrQuestions: picked.single),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: SwitchListTile(
                        title: const Text('زرار الصوت يقفل الأذان'),
                        subtitle: const Text(
                          'ضغطة على رفع الصوت أو خفضه توقف الأذان والإقامة.',
                        ),
                        value: settings.stopOnVolume,
                        onChanged: (bool on) =>
                            _save(settings.copyWith(stopOnVolume: on)),
                      ),
                    ),
                    const SizedBox(height: 24),
                  ],
                  sectionTitle('الأذكار', Icons.auto_awesome),
                  const SizedBox(height: 12),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        for (final (title, nudge, sun, keep) in [
                          (
                            'أذكار الصباح',
                            settings.morning,
                            'بعد الشروق',
                            (AdhkarNudge n) => settings.copyWith(morning: n),
                          ),
                          (
                            'أذكار المساء',
                            settings.evening,
                            'بعد المغرب',
                            (AdhkarNudge n) => settings.copyWith(evening: n),
                          ),
                        ]) ...[
                          _DailyAdhkarRow(
                            title: title,
                            detail: _nudgeSummary(nudge, sun),
                            value: nudge.on,
                            onToggle: (bool on) => _save(
                              keep(nudge.copyWith(on: on)),
                              turningOn: on,
                            ),
                            onTapDetail: () => showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              useSafeArea: true,
                              builder: (_) => _NudgeSheet(
                                title: title,
                                sun: sun,
                                nudge: nudge,
                                onChanged: (n) => _save(keep(n)),
                              ),
                            ),
                          ),
                          Divider(height: 1, color: scheme.outlineVariant),
                        ],
                        _DailyAdhkarRow(
                          title: 'أذكار النوم',
                          detail: _formatMinutesOfDay(settings.sleep.minutes),
                          value: settings.sleep.on,
                          onToggle: (bool on) => _save(
                            settings.copyWith(
                              sleep: settings.sleep.copyWith(on: on),
                            ),
                            turningOn: on,
                          ),
                          onTapDetail: () => _pickDailyTime(
                            current: settings.sleep,
                            onPicked: (int mins) => _save(
                              settings.copyWith(
                                sleep: settings.sleep.copyWith(minutes: mins),
                              ),
                            ),
                          ),
                        ),
                        Divider(height: 1, color: scheme.outlineVariant),
                        _DailyAdhkarRow(
                          title: 'أذكار بعد الصلاة',
                          detail:
                              'بعد الأذان بـ ${_minutesLabel(settings.afterPrayerMinutes)}',
                          value: settings.afterPrayerOn,
                          onToggle: (bool on) => _save(
                            settings.copyWith(afterPrayerOn: on),
                            turningOn: on,
                          ),
                          onTapDetail: () => _pickMinutes(
                            title: 'أذكار بعد الصلاة',
                            current: settings.afterPrayerMinutes,
                            options: _afterPrayerOptions,
                            onSelected: (int mins) => _save(
                              settings.copyWith(afterPrayerMinutes: mins),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: sectionTitle(
                          'تذكيرات مخصصة',
                          Icons.edit_notifications_outlined,
                        ),
                      ),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: wirdsReady
                            ? () => _openCustomEditor(
                                settings: settings,
                                wirds: wirds,
                              )
                            : null,
                        icon: const Icon(Icons.add_outlined),
                        label: const Text('إضافة'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (snap.hasError &&
                      snap.connectionState == ConnectionState.done)
                    const ErrorState(message: 'تعذّر تحميل الأوراد.')
                  else if (!wirdsReady)
                    const LoadingState(),
                  FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(48, 48),
                    ),
                    onPressed: wirdsReady
                        ? () => _addQuickDailyWird(settings, wirds)
                        : null,
                    icon: const Icon(Icons.notifications_active_outlined),
                    label: const Text('ذكرني بالورد اليومي'),
                  ),
                  const SizedBox(height: 12),
                  if (settings.custom.isEmpty)
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Text(
                          'لا توجد تذكيرات مخصصة بعد.',
                          style: text.bodyMedium?.copyWith(color: extra.muted),
                        ),
                      ),
                    )
                  else
                    for (int i = 0; i < settings.custom.length; i++) ...[
                      if (i > 0) const SizedBox(height: 12),
                      _CustomReminderCard(
                        reminder: settings.custom[i],
                        wirdTitle: settings.custom[i].wirdId == null
                            ? null
                            : wirdTitles[settings.custom[i].wirdId],
                        onToggle: (bool on) =>
                            _toggleCustom(settings, settings.custom[i], on),
                        onEdit: wirdsReady
                            ? () => _openCustomEditor(
                                settings: settings,
                                wirds: wirds,
                                existing: settings.custom[i],
                              )
                            : null,
                        onDelete: () =>
                            _deleteCustom(settings, settings.custom[i]),
                        wirdsReady: wirdsReady,
                      ),
                    ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

String _prayerSummary(PrayerAlert alert, int iqamaMinutes) {
  final List<String> parts = <String>[
    if (alert.adhan) 'أذان',
    if (alert.beforeMinutes > 0) 'قبله ${arabicDigits(alert.beforeMinutes)} د',
    if (iqamaMinutes > 0) 'إقامة ${arabicDigits(iqamaMinutes)} د',
  ];
  return parts.isEmpty ? 'متوقف' : parts.join(' · ');
}

String _ownOverrideLabel(PrayerAlert alert) {
  final List<String> parts = <String>[];
  if (!isIos) {
    final bool hasSound = alert.hasOwnVoice || alert.hasOwnIqamaSound;
    if (alert.hasOwnVolume && hasSound) {
      parts.add('صوت ومستوى مخصص');
    } else if (alert.hasOwnVolume) {
      parts.add('مستوى مخصص');
    } else if (hasSound) {
      parts.add('صوت مخصص');
    }
  }
  if (alert.hasOwnIqamaMinutes) {
    parts.add('إقامة مخصصة');
  }
  return parts.join(' · ');
}

/// One prayer: its name, a one-line summary and the adhan switch.
/// Tapping the row opens the settings for that prayer.
class _PrayerReminderRow extends StatelessWidget {
  const _PrayerReminderRow({
    required this.kind,
    required this.alert,
    required this.iqamaMinutes,
    required this.onToggleAdhan,
    required this.onTap,
  });

  final PrayerKind kind;
  final PrayerAlert alert;
  final int iqamaMinutes;
  final ValueChanged<bool> onToggleAdhan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);
    final String overrideLabel = _ownOverrideLabel(alert);
    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kind.arabicName, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Text(
                      _prayerSummary(alert, iqamaMinutes),
                      style: text.bodySmall?.copyWith(color: extra.muted),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (overrideLabel.isNotEmpty)
                      Text(
                        overrideLabel,
                        style: text.bodySmall?.copyWith(color: extra.accent),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 6),
          child: Switch(value: alert.adhan, onChanged: onToggleAdhan),
        ),
      ],
    );
  }
}

class _DailyAdhkarRow extends StatelessWidget {
  const _DailyAdhkarRow({
    required this.title,
    required this.detail,
    required this.value,
    required this.onToggle,
    required this.onTapDetail,
  });

  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onToggle;
  final VoidCallback onTapDetail;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onTapDetail,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 56),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(title, style: text.titleSmall),
                    const SizedBox(height: 2),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.schedule_outlined,
                          size: 16,
                          color: scheme.primary,
                        ),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(
                            detail,
                            style: text.bodyMedium?.copyWith(
                              color: scheme.primary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsetsDirectional.only(end: 8),
          child: Switch(value: value, onChanged: onToggle),
        ),
      ],
    );
  }
}

class _CustomReminderCard extends StatelessWidget {
  const _CustomReminderCard({
    required this.reminder,
    required this.wirdTitle,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
    required this.wirdsReady,
  });

  final CustomReminder reminder;
  final String? wirdTitle;
  final ValueChanged<bool> onToggle;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;
  final bool wirdsReady;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);
    final bool missingWird =
        wirdsReady && reminder.wirdId != null && wirdTitle == null;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(reminder.title, style: text.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        '${_formatMinutesOfDay(reminder.minutes)} • ${_weekdaysSummary(reminder.weekdays)}',
                        style: text.bodyMedium?.copyWith(color: extra.muted),
                      ),
                      if (wirdTitle != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          'الوِرد: $wirdTitle',
                          style: text.bodySmall?.copyWith(color: extra.muted),
                        ),
                      ] else if (missingWird) ...[
                        const SizedBox(height: 4),
                        Text(
                          'الوِرد المرتبط محذوف',
                          style: text.bodySmall?.copyWith(color: extra.muted),
                        ),
                      ],
                    ],
                  ),
                ),
                Switch(value: reminder.on, onChanged: onToggle),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_outlined),
                  label: const Text('تعديل'),
                ),
                TextButton.icon(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: onDelete,
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('حذف'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// When one of the adhkar reminders comes, and how often it comes back.
class _NudgeSheet extends StatefulWidget {
  const _NudgeSheet({
    required this.title,
    required this.sun,
    required this.nudge,
    required this.onChanged,
  });

  final String title;

  /// The default start, in words.
  final String sun;
  final AdhkarNudge nudge;
  final ValueChanged<AdhkarNudge> onChanged;

  @override
  State<_NudgeSheet> createState() => _NudgeSheetState();
}

class _NudgeSheetState extends State<_NudgeSheet> {
  late AdhkarNudge _nudge = widget.nudge;

  void _set(AdhkarNudge value) {
    setState(() => _nudge = value);
    widget.onChanged(value);
  }

  Future<int?> _pick(int minutes) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60),
    );
    return picked == null ? null : picked.hour * 60 + picked.minute;
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final fixed = _nudge.times.isNotEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.title, style: text.titleLarge),
          const SizedBox(height: 12),
          if (!fixed) ...[
            Text('البداية', style: text.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(widget.sun),
                  selected: _nudge.start == null,
                  onSelected: (_) => _set(_nudge.copyWith(start: () => null)),
                ),
                ChoiceChip(
                  label: Text(
                    _nudge.start == null
                        ? 'وقت محدد'
                        : _formatMinutesOfDay(_nudge.start!),
                  ),
                  selected: _nudge.start != null,
                  onSelected: (_) async {
                    final at = await _pick(_nudge.start ?? 7 * 60);
                    if (at != null && mounted) {
                      _set(_nudge.copyWith(start: () => at));
                    }
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text('التكرار', style: text.titleSmall),
            Wrap(
              spacing: 8,
              children: [
                for (final every in const [0, 30, 60, 120])
                  ChoiceChip(
                    label: Text(switch (every) {
                      0 => 'مرة واحدة',
                      30 => 'كل نصف ساعة',
                      60 => 'كل ساعة',
                      _ => 'كل ساعتين',
                    }),
                    selected: _nudge.every == every,
                    onSelected: (_) => _set(_nudge.copyWith(every: every)),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          Text('مواعيد ثابتة بدل التكرار', style: text.titleSmall),
          Wrap(
            spacing: 8,
            children: [
              for (final at in _nudge.times)
                InputChip(
                  label: Text(_formatMinutesOfDay(at)),
                  onDeleted: () => _set(
                    _nudge.copyWith(
                      times: [..._nudge.times.where((t) => t != at)],
                    ),
                  ),
                ),
              ActionChip(
                avatar: const Icon(Icons.add_rounded, size: 18),
                label: const Text('موعد'),
                onPressed: () async {
                  final at = await _pick(_nudge.times.lastOrNull ?? 8 * 60);
                  if (at != null && mounted && !_nudge.times.contains(at)) {
                    _set(_nudge.copyWith(times: [..._nudge.times, at]..sort()));
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MinutesPickerSheet extends StatelessWidget {
  const _MinutesPickerSheet({
    required this.title,
    required this.current,
    required this.options,
  });

  final String title;
  final int current;
  final List<int> options;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;
    final double maxHeight = MediaQuery.sizeOf(context).height * 0.7;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
            child: Text(title, style: text.titleLarge),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
          Flexible(
            child: ListView.builder(
              shrinkWrap: true,
              itemCount: options.length,
              itemBuilder: (BuildContext context, int index) {
                final int value = options[index];
                final bool selected = value == current;
                return ListTile(
                  minTileHeight: 48,
                  title: Text(_minutesLabel(value)),
                  trailing: selected
                      ? Icon(Icons.check_outlined, color: scheme.primary)
                      : null,
                  onTap: () => Navigator.of(context).pop(value),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

typedef _CustomReminderResult = ({
  String title,
  int minutes,
  Set<int> weekdays,
  int? wirdId,
});

class _CustomReminderDialog extends StatefulWidget {
  const _CustomReminderDialog({this.existing, required this.wirds});

  final CustomReminder? existing;
  final List<Wird> wirds;

  @override
  State<_CustomReminderDialog> createState() => _CustomReminderDialogState();
}

class _CustomReminderDialogState extends State<_CustomReminderDialog> {
  late final TextEditingController _title;
  late int _minutes;
  late Set<int> _selectedWeekdays;
  int? _wirdId;
  String? _error;

  @override
  void initState() {
    super.initState();
    final CustomReminder? existing = widget.existing;
    _title = TextEditingController(text: existing?.title ?? '');
    _minutes = existing?.minutes ?? 20 * 60;
    _selectedWeekdays = existing == null
        ? <int>{1, 2, 3, 4, 5, 6, 7}
        : Set<int>.of(existing.weekdays);
    final int? existingWirdId = existing?.wirdId;
    final bool validWird =
        existingWirdId != null &&
        widget.wirds.any((Wird w) => w.id == existingWirdId);
    _wirdId = validWird ? existingWirdId : null;
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
    );
    if (picked == null || !mounted) return;
    setState(() => _minutes = picked.hour * 60 + picked.minute);
  }

  void _submit() {
    final String title = _title.text.trim();
    if (title.isEmpty) {
      setState(() => _error = 'أدخل عنوان التذكير');
      return;
    }
    if (_selectedWeekdays.isEmpty) {
      setState(() => _error = 'اختر يوماً واحداً على الأقل');
      return;
    }
    Navigator.of(context).pop<_CustomReminderResult>((
      title: title,
      minutes: _minutes,
      weekdays: Set<int>.of(_selectedWeekdays),
      wirdId: _wirdId,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final TextTheme text = Theme.of(context).textTheme;

    return AlertDialog(
      title: Text(widget.existing == null ? 'تذكير جديد' : 'تعديل التذكير'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              autofocus: widget.existing == null,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => _submit(),
              decoration: const InputDecoration(
                labelText: 'عنوان التذكير',
                hintText: 'مثال: قراءة سورة الملك',
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: 16),
            Text('الوقت', style: text.labelLarge),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(minimumSize: const Size(48, 48)),
              onPressed: _pickTime,
              icon: const Icon(Icons.schedule_outlined),
              label: Text(_formatMinutesOfDay(_minutes)),
            ),
            const SizedBox(height: 16),
            Text('الأيام', style: text.labelLarge),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (int day, String label) in _weekdays)
                  FilterChip(
                    label: Text(label),
                    selected: _selectedWeekdays.contains(day),
                    onSelected: (bool selected) {
                      setState(() {
                        if (selected) {
                          _selectedWeekdays.add(day);
                        } else {
                          _selectedWeekdays.remove(day);
                        }
                        if (_error != null) _error = null;
                      });
                    },
                  ),
              ],
            ),
            if (widget.wirds.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('ربط بوِرد (اختياري)', style: text.labelLarge),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ChoiceChip(
                    label: const Text('بدون وِرد'),
                    selected: _wirdId == null,
                    onSelected: (_) => setState(() => _wirdId = null),
                  ),
                  for (final Wird wird in widget.wirds)
                    ChoiceChip(
                      label: Text(wird.label),
                      selected: _wirdId == wird.id,
                      onSelected: (_) => setState(() => _wirdId = wird.id),
                    ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(
                _error!,
                style: text.bodySmall?.copyWith(color: scheme.error),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('إلغاء'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _submit,
          child: const Text('حفظ'),
        ),
      ],
    );
  }
}

/// One prayer's iqama minutes, changed by one or by five.
class _IqamaRow extends StatelessWidget {
  const _IqamaRow({
    required this.name,
    required this.minutes,
    required this.planned,
    required this.onChanged,
  });

  final String name;

  /// 0 when this prayer's iqama is off.
  final int minutes;
  final int planned;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final TextStyle? style = Theme.of(context).textTheme.bodyMedium;
    final int from = minutes > 0 ? minutes : planned;
    // The same plus and minus buttons as the app's other steppers; the steps
    // of five are text buttons in the same theme.
    Widget step(int by) {
      final String label =
          '${by > 0 ? 'زيادة' : 'إنقاص'} ${_minutesLabel(by.abs())}';
      void change() => onChanged((from + by).clamp(1, kMaxAlertMinutes));
      final Key key = ValueKey('iqama:$name:$by');
      final ButtonStyle size = IconButton.styleFrom(
        minimumSize: const Size(48, 48),
        padding: EdgeInsets.zero,
      );
      if (by.abs() == 1) {
        return IconButton(
          key: key,
          style: size,
          tooltip: '$label لإقامة $name',
          icon: Icon(by > 0 ? Icons.add_rounded : Icons.remove_rounded),
          onPressed: change,
        );
      }
      return Semantics(
        label: '$label لإقامة $name',
        button: true,
        excludeSemantics: true,
        onTap: change,
        child: TextButton(
          key: key,
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: EdgeInsets.zero,
          ),
          onPressed: change,
          child: Text(
            '${by > 0 ? '+' : '−'}${arabicDigits(by.abs())}',
            textDirection: TextDirection.ltr,
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(child: Text(name, style: style)),
        step(-5),
        step(-1),
        SizedBox(
          width: 52,
          child: Text(
            minutes > 0 ? '${arabicDigits(minutes)} د' : 'متوقف',
            textAlign: TextAlign.center,
            style: style,
          ),
        ),
        step(1),
        step(5),
      ],
    );
  }
}

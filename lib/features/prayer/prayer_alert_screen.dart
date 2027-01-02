import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/platform.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/prayer/prayer_config.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../data/reminders/adhan_backend.dart';
import '../../data/reminders/adhan_voices.dart';
import '../../data/reminders/notification_service.dart';
import '../../data/reminders/reminder_settings.dart';
import '../../theme/app_theme.dart';
import '../settings/permissions.dart';
import '../../theme/sky.dart';
import 'adhan_voice_sheet.dart';
import 'prayer_format.dart';

const List<int> _minuteChips = <int>[5, 10, 15, 20, 30, 45, 60];

String _offsetLabel(int offset) {
  if (offset == 0) return 'بدون تعديل';
  if (offset > 0) return '+${arabicDigits(offset)} د';
  return '-${arabicDigits(offset.abs())} د';
}

String _minutesText(int minutes) => minutes <= 10
    ? '${arabicDigits(minutes)} دقائق'
    : '${arabicDigits(minutes)} دقيقة';

class PrayerAlertScreen extends StatefulWidget {
  const PrayerAlertScreen({super.key, required this.kind});

  final PrayerKind kind;

  @override
  State<PrayerAlertScreen> createState() => _PrayerAlertScreenState();
}

class _PrayerAlertScreenState extends State<PrayerAlertScreen>
    with WidgetsBindingObserver {
  Set<AdhanPermission> _missing = const <AdhanPermission>{};
  bool _checkedMissing = false;
  bool _reciter = false;
  bool _silent = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_checkedMissing) {
      _checkedMissing = true;
      unawaited(_refreshMissing());
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshMissing());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  Future<void> _refreshMissing() async {
    final NotificationService? notifications = AppScope.of(
      context,
    ).notifications;
    if (notifications == null) return;
    final Set<AdhanPermission> missing = await notifications.adhan.missing();
    final bool reciter = await notifications.adhan.hasReciter();
    final bool silent = await notifications.adhan.phoneSilent();
    if (!mounted) return;
    setState(() {
      _missing = missing;
      _reciter = reciter;
      _silent = silent;
    });
  }

  Future<void> _saveAlert(PrayerAlert alert, {bool turningOn = false}) async {
    final AppScope scope = AppScope.of(context);
    if (turningOn) {
      final NotificationService? notifications = scope.notifications;
      if (notifications != null &&
          !await notifications.hasNotificationPermission()) {
        await notifications.requestPermissions();
        if (!mounted) return;
      }
    }
    final ReminderSettings settings = scope.user.reminders;
    final Map<PrayerKind, PrayerAlert> prayers = <PrayerKind, PrayerAlert>{
      ...settings.prayers,
      widget.kind: alert,
    };
    await scope.user.setReminders(settings.copyWith(prayers: prayers));
  }

  PrayerAlert get _currentAlert =>
      AppScope.of(context).user.reminders.alert(widget.kind);

  Future<void> _toggleEvent(AlertEvent event, bool on) async {
    final ReminderSettings settings = AppScope.of(context).user.reminders;
    final PrayerAlert alert = settings.alert(widget.kind);
    final PrayerAlert next = switch (event) {
      AlertEvent.adhan => alert.copyWith(adhan: on),
      AlertEvent.before => alert.copyWith(
        beforeMinutes: on
            ? (alert.beforeMinutes > 0 ? alert.beforeMinutes : 10)
            : 0,
      ),
      AlertEvent.iqama => alert.copyWith(
        iqamaMinutes: on
            ? () => settings.iqamaMinutes > 0
                  ? null
                  : ((alert.iqamaMinutes ?? 0) > 0
                        ? alert.iqamaMinutes
                        : kDefaultIqamaMinutes)
            : () => settings.iqamaMinutes > 0 ? 0 : null,
      ),
    };
    await _saveAlert(next, turningOn: on);
  }

  Future<void> _setMinutes(AlertEvent event, int minutes) async {
    final PrayerAlert alert = _currentAlert;
    final int clamped = minutes.clamp(1, kMaxAlertMinutes);
    final PrayerAlert next = switch (event) {
      AlertEvent.before => alert.copyWith(beforeMinutes: clamped),
      AlertEvent.iqama => alert.copyWith(iqamaMinutes: () => clamped),
      AlertEvent.adhan => alert,
    };
    await _saveAlert(next);
  }

  Future<void> _followGeneralIqamaMinutes() async {
    final ReminderSettings settings = AppScope.of(context).user.reminders;
    await _saveAlert(
      _currentAlert.copyWith(iqamaMinutes: () => null),
      turningOn: settings.iqamaMinutes > 0,
    );
  }

  Future<void> _setStyle(AlertEvent event, AlertStyle style) async {
    await _saveAlert(_currentAlert.withStyle(event, style));
  }

  Future<void> _setSound(
    AlertEvent event,
    ({String uri, String name})? picked,
  ) {
    final AlertStyle style = _currentAlert.style(event);
    return _setStyle(event, style.copyWith(sound: () => picked));
  }

  Future<void> _setVolume(int? value) =>
      _saveAlert(_currentAlert.copyWith(volume: () => value));

  String _generalVoiceName(ReminderSettings settings) {
    if (widget.kind == PrayerKind.fajr) {
      return defaultSoundName(AlertEvent.adhan, _reciter);
    }
    return voiceDisplayName(
      uri: settings.adhanVoice,
      savedName: settings.adhanVoiceName,
      event: AlertEvent.adhan,
      reciter: _reciter,
    );
  }

  String _generalIqamaVoiceName(ReminderSettings settings) => voiceDisplayName(
    uri: settings.iqamaVoice,
    savedName: settings.iqamaVoiceName,
    event: AlertEvent.iqama,
    reciter: _reciter,
  );

  Future<void> _testEvent(AlertEvent event) async {
    final AppScope scope = AppScope.of(context);
    final NotificationService? notifications = scope.notifications;
    if (notifications == null) return;
    final ReminderSettings settings = scope.user.reminders;
    final int effectiveIqama = settings.effectiveIqamaMinutes(widget.kind);
    final String name = widget.kind.arabicName;
    final (String title, String body) = switch (event) {
      AlertEvent.before => (
        'اقتربت صلاة $name',
        'قبل أذان $name بـ ${_minutesText(_currentAlert.beforeMinutes)}',
      ),
      AlertEvent.adhan => (
        'حان الآن أذان $name',
        'بتوقيت ${scope.user.prayerConfig.place.name}',
      ),
      AlertEvent.iqama => (
        'إقامة صلاة $name',
        'بعد أذان $name بـ ${_minutesText(effectiveIqama)}',
      ),
    };
    await notifications.adhan.test(
      adhanAlarm(
        settings,
        widget.kind,
        event: event,
        at: scope.clock(),
        title: title,
        body: body,
      ),
    );
  }

  Future<void> _openSoundSheet(AlertEvent event) async {
    final AppScope scope = AppScope.of(context);
    final NotificationService? notifications = scope.notifications;
    final ReminderSettings settings = scope.user.reminders;
    final AlertStyle style = _currentAlert.style(event);
    final bool isAdhan = event == AlertEvent.adhan;
    final bool isIqama = event == AlertEvent.iqama;
    final bool canFollowGeneral = isAdhan || isIqama;
    final VoicePick? picked = await showAdhanVoiceSheet(
      context,
      event: event,
      isFajr: widget.kind == PrayerKind.fajr,
      reciter: _reciter,
      selectedSound: style.sound,
      allowFollowGeneral: canFollowGeneral,
      followSubtitle: isAdhan
          ? (widget.kind == PrayerKind.fajr
                ? 'أذان الفجر له صوته الخاص، ولا يتأثر بالصوت العام.'
                : 'الصوت العام: ${_generalVoiceName(settings)}')
          : isIqama
          ? 'الصوت العام: ${_generalIqamaVoiceName(settings)}'
          : null,
      showFile: notifications != null,
    );
    if (picked == null || !mounted) return;
    switch (picked.kind) {
      case VoicePickKind.followGeneral:
        await _setSound(event, null);
        return;
      case VoicePickKind.appDefault:
        if (canFollowGeneral) {
          await _setSound(event, (
            uri: kAppDefaultSound,
            name: defaultSoundName(event, _reciter),
          ));
        } else {
          await _setSound(event, null);
        }
        return;
      case VoicePickKind.otherDefault:
        await _setSound(event, isIqama ? kBundledIqama : kCc0Adhan);
        return;
      case VoicePickKind.voice:
        final String uri = picked.voice!;
        final voice = kAdhanVoices.firstWhere((v) => v.uri == uri);
        await _setSound(event, (uri: voice.uri, name: voice.name));
        return;
      case VoicePickKind.file:
        if (notifications == null) return;
        final ({String uri, String name})? file = await notifications.adhan
            .pickSound();
        if (file == null || !mounted) return;
        await _setSound(event, file);
        return;
    }
  }

  Future<void> _setOffset(int minutes) async {
    final AppScope scope = AppScope.of(context);
    final PrayerConfig config = scope.user.prayerConfig;
    final int clamped = minutes.clamp(-kMaxPrayerOffset, kMaxPrayerOffset);
    await scope.user.setPrayerConfig(config.withOffset(widget.kind, clamped));
  }

  @override
  Widget build(BuildContext context) {
    final AppScope scope = AppScope.of(context);
    final PrayerKind kind = widget.kind;
    final bool hasNotifications = scope.notifications != null;

    return Scaffold(
      appBar: AppBar(title: Text('إعدادات صلاة ${kind.arabicName}')),
      body: ListenableBuilder(
        listenable: scope.user,
        builder: (BuildContext context, _) {
          final ReminderSettings settings = scope.user.reminders;
          final PrayerAlert alert = settings.alert(kind);
          final PrayerConfig config = scope.user.prayerConfig;
          final DateTime now = scope.clock();
          final PrayerDay today = prayerDayFor(config, now);
          final DateTime time = today.times[kind]!;
          final int offset = config.offsets[kind] ?? 0;
          final TextTheme text = Theme.of(context).textTheme;
          final String generalVoice = _generalVoiceName(settings);
          final String generalIqamaVoice = _generalIqamaVoiceName(settings);
          final int effectiveIqama = settings.effectiveIqamaMinutes(kind);

          final bool anyPopup =
              (alert.beforeMinutes > 0 &&
                  alert.style(AlertEvent.before).popup) ||
              (alert.adhan && alert.style(AlertEvent.adhan).popup) ||
              (effectiveIqama > 0 && alert.style(AlertEvent.iqama).popup);

          // The window needs more than the background: only if one is wanted.
          final bool notAllowed = _missing.any(
            (permission) => permission == AdhanPermission.battery || anyPopup,
          );

          Widget alertSection({
            required AlertEvent event,
            required String title,
            required bool isOn,
            int? minutes,
            bool? minutesFollowGeneral,
            String? generalMinutesLabel,
            VoidCallback? onFollowGeneralMinutes,
          }) {
            final AlertStyle style = alert.style(event);
            final bool isAdhan = event == AlertEvent.adhan;
            final bool isIqama = event == AlertEvent.iqama;
            final bool followsGeneral =
                (isAdhan || isIqama) && style.sound == null;
            return _AlertSection(
              title: title,
              isOn: isOn,
              minutes: minutes,
              minutesFollowGeneral: minutesFollowGeneral,
              generalMinutesLabel: generalMinutesLabel,
              onFollowGeneralMinutes: onFollowGeneralMinutes,
              style: style,
              soundName: voiceDisplayName(
                uri: style.sound,
                savedName: style.soundName,
                event: event,
                reciter: _reciter,
              ),
              followsGeneral: followsGeneral,
              generalSoundName: followsGeneral
                  ? (isAdhan ? generalVoice : generalIqamaVoice)
                  : null,
              // The reciter's Fajr adhan already has its own words.
              showFajrHint:
                  !_reciter &&
                  kind == PrayerKind.fajr &&
                  event == AlertEvent.adhan,
              hasNotifications: hasNotifications,
              silentNow: _silent,
              onToggle: (bool on) => unawaited(_toggleEvent(event, on)),
              onMinutesChanged: (int value) =>
                  unawaited(_setMinutes(event, value)),
              onStyleChanged: (AlertStyle style) =>
                  unawaited(_setStyle(event, style)),
              onTest: () => unawaited(_testEvent(event)),
              onStop: () => unawaited(
                scope.notifications?.adhan.stop() ?? Future<void>.value(),
              ),
              onSoundTap: () => unawaited(_openSoundSheet(event)),
            );
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
            children: [
              _SkyCard(kind: kind, time: time),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text('تعديل الوقت', style: text.titleSmall),
                          ),
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                            ),
                            onPressed: offset != 0
                                ? () => unawaited(_setOffset(0))
                                : null,
                            child: const Text('إعادة تعيين'),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          IconButton(
                            tooltip: 'إنقاص دقيقة',
                            icon: const Icon(Icons.remove),
                            onPressed: offset > -kMaxPrayerOffset
                                ? () => unawaited(_setOffset(offset - 1))
                                : null,
                          ),
                          Expanded(
                            child: Text(
                              _offsetLabel(offset),
                              textAlign: TextAlign.center,
                              style: text.titleMedium,
                            ),
                          ),
                          IconButton(
                            tooltip: 'زيادة دقيقة',
                            icon: const Icon(Icons.add),
                            onPressed: offset < kMaxPrayerOffset
                                ? () => unawaited(_setOffset(offset + 1))
                                : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              alertSection(
                event: AlertEvent.before,
                title: 'قبل الأذان',
                isOn: alert.beforeMinutes > 0,
                minutes: alert.beforeMinutes > 0 ? alert.beforeMinutes : null,
              ),
              const SizedBox(height: 10),
              alertSection(
                event: AlertEvent.adhan,
                title: 'الأذان',
                isOn: alert.adhan,
              ),
              const SizedBox(height: 10),
              alertSection(
                event: AlertEvent.iqama,
                title: 'الإقامة',
                isOn: effectiveIqama > 0,
                minutes: effectiveIqama > 0 ? effectiveIqama : null,
                minutesFollowGeneral: alert.iqamaMinutes == null,
                generalMinutesLabel: settings.iqamaMinutes > 0
                    ? _minutesText(settings.iqamaMinutes)
                    : 'متوقف',
                onFollowGeneralMinutes: () =>
                    unawaited(_followGeneralIqamaMinutes()),
              ),
              if (!isIos) ...[
                const SizedBox(height: 12),
                _PrayerVolumeCard(
                  volume: alert.volume,
                  generalVolume: settings.adhanVolume,
                  onFollowGeneral: () => unawaited(_setVolume(null)),
                  onCustom: () => unawaited(
                    _setVolume(alert.volume ?? settings.adhanVolume ?? 100),
                  ),
                  onChanged: (int value) => unawaited(_setVolume(value)),
                ),
              ],
              if (hasNotifications && notAllowed) ...[
                const SizedBox(height: 16),
                PermissionsNotice(
                  message: 'ينقص إذن حتى يعمل الأذان كما ينبغي.',
                  onReturn: _refreshMissing,
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

class _SkyCard extends StatelessWidget {
  const _SkyCard({required this.kind, required this.time});

  final PrayerKind kind;
  final DateTime time;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final Sky sky = Sky.of(kind);
    final Color on = sky.onColor;
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadii.card),
      child: CustomPaint(
        painter: SkyPainter(sky, body: const Offset(0.16, 0.45)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                Icon(prayerIcon(kind), color: on, size: 26),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        kind.arabicName,
                        style: text.titleMedium?.copyWith(
                          color: on,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatPrayerTime(time),
                        style: text.titleMedium?.copyWith(
                          color: on,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _PrayerVolumeCard extends StatelessWidget {
  const _PrayerVolumeCard({
    required this.volume,
    required this.generalVolume,
    required this.onFollowGeneral,
    required this.onCustom,
    required this.onChanged,
  });

  final int? volume;
  final int? generalVolume;
  final VoidCallback onFollowGeneral;
  final VoidCallback onCustom;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);
    final int? shown = volume;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('مستوى صوت الصلاة', style: text.titleSmall),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('يتبع الإعداد العام'),
                  selected: shown == null,
                  onSelected: (_) => onFollowGeneral(),
                ),
                ChoiceChip(
                  label: const Text('مستوى مخصص'),
                  selected: shown != null,
                  onSelected: (_) => onCustom(),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              shown == null
                  ? (generalVolume == null
                        ? 'يتبع الإعداد العام: صوت الهاتف كما هو.'
                        : 'يتبع الإعداد العام: ${arabicDigits(generalVolume!)}')
                  : 'مستوى خاص بهذه الصلاة.',
              style: text.bodySmall?.copyWith(color: extra.muted),
            ),
            if (shown != null) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  Expanded(
                    child: Slider(
                      value: shown.clamp(0, 100).toDouble(),
                      min: 0,
                      max: 100,
                      divisions: 100,
                      label: arabicDigits(shown),
                      onChanged: (double value) => onChanged(value.round()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 44,
                    child: Text(
                      arabicDigits(shown),
                      textAlign: TextAlign.center,
                      style: text.titleSmall,
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AlertSection extends StatelessWidget {
  const _AlertSection({
    required this.title,
    required this.isOn,
    required this.minutes,
    this.minutesFollowGeneral,
    this.generalMinutesLabel,
    this.onFollowGeneralMinutes,
    required this.style,
    required this.soundName,
    required this.followsGeneral,
    required this.generalSoundName,
    required this.showFajrHint,
    required this.hasNotifications,
    required this.silentNow,
    required this.onToggle,
    required this.onMinutesChanged,
    required this.onStyleChanged,
    required this.onTest,
    required this.onStop,
    required this.onSoundTap,
  });

  final String title;
  final bool isOn;
  final int? minutes;
  final bool? minutesFollowGeneral;
  final String? generalMinutesLabel;
  final VoidCallback? onFollowGeneralMinutes;
  final AlertStyle style;
  final String soundName;
  final bool followsGeneral;
  final String? generalSoundName;
  final bool showFajrHint;
  final bool hasNotifications;

  /// The phone is on silent or vibrate now.
  final bool silentNow;
  final ValueChanged<bool> onToggle;
  final ValueChanged<int> onMinutesChanged;
  final ValueChanged<AlertStyle> onStyleChanged;
  final VoidCallback onTest;
  final VoidCallback onStop;
  final VoidCallback onSoundTap;

  @override
  Widget build(BuildContext context) {
    final TextTheme text = Theme.of(context).textTheme;
    final AppColors extra = AppColors.of(context);

    final Widget soundRow = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Icon(Icons.music_note_outlined, size: 20, color: extra.accent),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'الصوت',
                    style: text.labelSmall?.copyWith(color: extra.muted),
                  ),
                  Text(
                    followsGeneral ? 'يتبع الإعداد العام' : soundName,
                    style: text.bodyMedium,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (followsGeneral && generalSoundName != null)
                    Text(
                      generalSoundName!,
                      style: text.bodySmall?.copyWith(color: extra.muted),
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
    );

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 52),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 6, 4),
              child: Row(
                children: [
                  Expanded(child: Text(title, style: text.titleSmall)),
                  Switch(value: isOn, onChanged: onToggle),
                ],
              ),
            ),
          ),
          if (!isOn &&
              minutesFollowGeneral == false &&
              generalMinutesLabel != null &&
              onFollowGeneralMinutes != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
              child: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    'موقوفة لهذه الصلاة (الإعداد العام: $generalMinutesLabel)',
                    style: text.bodySmall?.copyWith(color: extra.muted),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(48, 40),
                    ),
                    onPressed: onFollowGeneralMinutes,
                    child: const Text('يتبع الإعداد العام'),
                  ),
                ],
              ),
            ),
          if (isOn)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (minutes != null) ...[
                    if (minutesFollowGeneral != null &&
                        generalMinutesLabel != null &&
                        onFollowGeneralMinutes != null) ...[
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: const Text('يتبع الإعداد العام'),
                            selected: minutesFollowGeneral!,
                            onSelected: (_) => onFollowGeneralMinutes!(),
                          ),
                          ChoiceChip(
                            label: const Text('وقت مخصص'),
                            selected: !minutesFollowGeneral!,
                            onSelected: (_) => onMinutesChanged(minutes!),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        minutesFollowGeneral!
                            ? 'يتبع الإعداد العام: $generalMinutesLabel'
                            : 'وقت خاص بهذه الصلاة (الإعداد العام: $generalMinutesLabel)',
                        style: text.bodySmall?.copyWith(color: extra.muted),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final int value in _minuteChips)
                          ChoiceChip(
                            label: Text('${arabicDigits(value)} د'),
                            selected: minutes == value,
                            onSelected: (_) => onMinutesChanged(value),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'إنقاص الدقائق',
                          icon: const Icon(Icons.remove),
                          onPressed: minutes! > 1
                              ? () => onMinutesChanged(minutes! - 1)
                              : null,
                        ),
                        Expanded(
                          child: Text(
                            _minutesText(minutes!),
                            textAlign: TextAlign.center,
                            style: text.titleSmall,
                          ),
                        ),
                        IconButton(
                          tooltip: 'زيادة الدقائق',
                          icon: const Icon(Icons.add),
                          onPressed: minutes! < kMaxAlertMinutes
                              ? () => onMinutesChanged(minutes! + 1)
                              : null,
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                  ],
                  // How it sounds is Android's to decide on an iPhone.
                  if (!isIos) ...[
                    SegmentedButton<bool>(
                      showSelectedIcon: false,
                      segments: const <ButtonSegment<bool>>[
                        ButtonSegment<bool>(
                          value: true,
                          label: Text('شاشة منبثقة'),
                        ),
                        ButtonSegment<bool>(value: false, label: Text('إشعار')),
                      ],
                      selected: <bool>{style.popup},
                      onSelectionChanged: (Set<bool> picked) =>
                          onStyleChanged(style.copyWith(popup: picked.single)),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: Text('يرن في الصامت', style: text.bodyMedium),
                        ),
                        Switch(
                          value: style.ringInSilent,
                          onChanged: (bool value) => onStyleChanged(
                            style.copyWith(ringInSilent: value),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'يرن في وضع عدم الإزعاج',
                            style: text.bodyMedium,
                          ),
                        ),
                        Switch(
                          value: style.ringInDnd,
                          onChanged: (bool value) =>
                              onStyleChanged(style.copyWith(ringInDnd: value)),
                        ),
                      ],
                    ),
                    if (silentNow && !style.ringInSilent)
                      Text(
                        'هاتفك على الصامت الآن، فلن تسمع هذا التنبيه.',
                        style: text.bodySmall?.copyWith(color: extra.accent),
                      ),
                    const SizedBox(height: 4),
                    InkWell(onTap: onSoundTap, child: soundRow),
                    if (showFajrHint)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          'اختر أذان الفجر لأحمد خلف، أو أضف تسجيلاً من هاتفك.',
                          style: text.bodySmall?.copyWith(color: extra.muted),
                        ),
                      ),
                    if (hasNotifications) ...[
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: onTest,
                              icon: const Icon(Icons.play_arrow_rounded),
                              label: const Text('تجربة'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(48, 48),
                              ),
                              onPressed: onStop,
                              icon: const Icon(Icons.stop_rounded),
                              label: const Text('إيقاف'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

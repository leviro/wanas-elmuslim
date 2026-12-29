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
import '../../data/reminders/notification_service.dart';
import '../../data/reminders/reminder_settings.dart';
import '../../theme/app_theme.dart';
import '../settings/permissions.dart';
import '../../theme/sky.dart';
import 'prayer_format.dart';

const List<int> _minuteChips = <int>[5, 10, 15, 20, 30, 45, 60];

/// The CC0 adhan, named after the author its source gives (docs/licenses.md).
const ({String uri, String name}) _cc0Adhan = (
  uri: 'raw:adhan',
  name: 'أذان آدم سيناجدا',
);

/// Adhans by others, carried in the app under their licences
/// (THIRD_PARTY_NOTICES.md). The Fajr one has «الصلاة خير من النوم».
const List<({String uri, String name, bool fajr})> _adhanVoices = [
  (uri: 'raw:adhan_nabawi', name: 'أذان المسجد النبوي', fajr: false),
  (uri: 'raw:adhan_khalaf_1', name: 'أذان أحمد خلف ١', fajr: false),
  (uri: 'raw:adhan_khalaf_2', name: 'أذان أحمد خلف ٢', fajr: false),
  (uri: 'raw:adhan_khalaf_fajr', name: 'أذان الفجر لأحمد خلف', fajr: true),
];

String _defaultSoundName(AlertEvent event, bool reciter) => switch (event) {
  AlertEvent.adhan => reciter ? 'أذان الشيخ حسام حسنين' : _cc0Adhan.name,
  AlertEvent.before => 'نغمة التنبيه',
  AlertEvent.iqama => reciter ? 'إقامة الشيخ حسام حسنين' : 'إقامة التطبيق',
};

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
    final PrayerAlert alert = _currentAlert;
    final PrayerAlert next = switch (event) {
      AlertEvent.adhan => alert.copyWith(adhan: on),
      AlertEvent.before => alert.copyWith(
        beforeMinutes: on
            ? (alert.beforeMinutes > 0 ? alert.beforeMinutes : 10)
            : 0,
      ),
      AlertEvent.iqama => alert.copyWith(
        iqamaMinutes: on
            ? (alert.iqamaMinutes > 0
                  ? alert.iqamaMinutes
                  : kDefaultIqamaMinutes)
            : 0,
      ),
    };
    await _saveAlert(next, turningOn: on);
  }

  Future<void> _setMinutes(AlertEvent event, int minutes) async {
    final PrayerAlert alert = _currentAlert;
    final int clamped = minutes.clamp(1, kMaxAlertMinutes);
    final PrayerAlert next = switch (event) {
      AlertEvent.before => alert.copyWith(beforeMinutes: clamped),
      AlertEvent.iqama => alert.copyWith(iqamaMinutes: clamped),
      AlertEvent.adhan => alert,
    };
    await _saveAlert(next);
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

  Future<void> _testEvent(AlertEvent event) async {
    final AppScope scope = AppScope.of(context);
    final NotificationService? notifications = scope.notifications;
    if (notifications == null) return;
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
        'بعد أذان $name بـ ${_minutesText(_currentAlert.iqamaMinutes)}',
      ),
    };
    await notifications.adhan.test(
      adhanAlarm(
        scope.user.reminders,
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
    final AlertStyle style = _currentAlert.style(event);
    final String defaultName = _defaultSoundName(event, _reciter);
    final String? picked = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (BuildContext context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Text(
                'الصوت',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            ListTile(
              minTileHeight: 56,
              leading: const Icon(Icons.music_note_outlined),
              title: Text(defaultName),
              trailing: style.sound == null
                  ? Icon(
                      Icons.check_outlined,
                      color: Theme.of(context).colorScheme.primary,
                    )
                  : null,
              onTap: () => Navigator.of(context).pop('default'),
            ),
            // Beside the reciter's, the other adhan the app carries.
            if (_reciter && event == AlertEvent.adhan)
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.music_note_outlined),
                title: Text(_cc0Adhan.name),
                trailing: style.sound == _cc0Adhan.uri
                    ? Icon(
                        Icons.check_outlined,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(context).pop('other'),
              ),
            if (event == AlertEvent.adhan)
              for (final voice in _adhanVoices)
                if (voice.fajr == (widget.kind == PrayerKind.fajr))
                  ListTile(
                    minTileHeight: 56,
                    leading: const Icon(Icons.record_voice_over_outlined),
                    title: Text(voice.name),
                    trailing: style.sound == voice.uri
                        ? Icon(
                            Icons.check_outlined,
                            color: Theme.of(context).colorScheme.primary,
                          )
                        : null,
                    onTap: () => Navigator.of(context).pop(voice.uri),
                  ),
            if (notifications != null)
              ListTile(
                minTileHeight: 56,
                leading: const Icon(Icons.folder_open_outlined),
                title: const Text('اختر ملفاً من الهاتف'),
                onTap: () => Navigator.of(context).pop('file'),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null || !mounted) return;
    if (picked == 'default') {
      await _setSound(event, null);
      return;
    }
    if (picked == 'other') {
      await _setSound(event, _cc0Adhan);
      return;
    }
    for (final voice in _adhanVoices) {
      if (picked != voice.uri) continue;
      await _setSound(event, (uri: voice.uri, name: voice.name));
      return;
    }
    if (notifications == null) return;
    final ({String uri, String name})? file = await notifications.adhan
        .pickSound();
    if (file == null || !mounted) return;
    await _setSound(event, file);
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

          final bool anyPopup =
              (alert.beforeMinutes > 0 &&
                  alert.style(AlertEvent.before).popup) ||
              (alert.adhan && alert.style(AlertEvent.adhan).popup) ||
              (alert.iqamaMinutes > 0 && alert.style(AlertEvent.iqama).popup);

          // The window needs more than the background: only if one is wanted.
          final bool notAllowed = _missing.any(
            (permission) => permission == AdhanPermission.battery || anyPopup,
          );

          Widget alertSection({
            required AlertEvent event,
            required String title,
            required bool isOn,
            int? minutes,
          }) => _AlertSection(
            title: title,
            isOn: isOn,
            minutes: minutes,
            style: alert.style(event),
            defaultSoundName: _defaultSoundName(event, _reciter),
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
                isOn: alert.iqamaMinutes > 0,
                minutes: alert.iqamaMinutes > 0 ? alert.iqamaMinutes : null,
              ),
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

class _AlertSection extends StatelessWidget {
  const _AlertSection({
    required this.title,
    required this.isOn,
    required this.minutes,
    required this.style,
    required this.defaultSoundName,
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
  final AlertStyle style;
  final String defaultSoundName;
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
                    // Earlier versions saved this one under another name.
                    style.sound == _cc0Adhan.uri
                        ? _cc0Adhan.name
                        : style.soundName ?? defaultSoundName,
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
          if (isOn)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (minutes != null) ...[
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

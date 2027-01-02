/// Asks about one prayer: whether it was prayed, where, and what got in the way.
library;

import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/tick.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/checklist.dart';
import '../../data/companion.dart';
import '../../data/prayer/prayer_kind.dart';
import '../../theme/app_theme.dart';
import '../prayer/prayer_alert_screen.dart';
import '../prayer/prayer_format.dart';

class FollowUpScreen extends StatefulWidget {
  const FollowUpScreen({super.key, required this.prayer, required this.day});

  final PrayerKind prayer;
  final DateTime day;

  @override
  State<FollowUpScreen> createState() => _FollowUpScreenState();
}

class _FollowUpScreenState extends State<FollowUpScreen> {
  bool _loaded = false;
  bool _prayed = false;

  /// The user said they have not prayed yet.
  bool _notYet = false;
  PrayedAt? _at;
  Obstacle? _obstacle;
  Hadith? _hadith;
  Timer? _unlockTimer;

  String get _item => 'prayer:${widget.prayer.name}';

  @override
  void initState() {
    super.initState();
    _unlockTimer = Timer.periodic(
      const Duration(seconds: 1),
      (_) => _checkAvailable(),
    );
  }

  @override
  void dispose() {
    _unlockTimer?.cancel();
    super.dispose();
  }

  void _checkAvailable() {
    if (!mounted) return;
    final scope = AppScope.of(context);
    if (isTaskAvailable(
      _item,
      scope.user.prayerConfig,
      widget.day,
      scope.clock(),
    )) {
      _unlockTimer?.cancel();
      _unlockTimer = null;
      setState(() {});
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loaded) unawaited(_load());
  }

  Future<void> _load() async {
    final scope = AppScope.of(context);
    final done = await scope.user.checkedItems(widget.day);
    final answer = await scope.user.answer(widget.day, widget.prayer.name);
    final hadiths = await scope.adhkar.hadiths('prayer');
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _prayed = done.contains(_item);
      _at = answer.at;
      _obstacle = answer.obstacle;
      // A different one from one prayer to the next.
      if (hadiths.isNotEmpty) {
        _hadith =
            hadiths[(widget.day.day * 5 + widget.prayer.index) %
                hadiths.length];
      }
    });
  }

  Future<void> _save() => AppScope.of(context).user.saveAnswer(
    widget.day,
    widget.prayer.name,
    at: _at,
    obstacle: _obstacle,
  );

  Future<void> _pray(PrayedAt? at) async {
    final scope = AppScope.of(context);
    final user = scope.user;
    final now = scope.clock();

    if (!isTaskAvailable(_item, user.prayerConfig, widget.day, now)) {
      return;
    }
    setState(() {
      if (!_prayed || at != _at) _obstacle = null;
      _prayed = true;
      _notYet = false;
      _at = at;
    });
    unawaited(playTick());
    if (!await setTaskChecked(user, _item, widget.day, true, now)) return;
    if (mounted) await _save();
  }

  void _because(Obstacle obstacle) {
    setState(() => _obstacle = obstacle);
    unawaited(_save());
  }

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final theme = Theme.of(context);
    final man = scope.user.gender == Gender.man;
    final name = widget.prayer.arabicName;
    final now = scope.clock();
    final available = isTaskAvailable(
      _item,
      scope.user.prayerConfig,
      widget.day,
      now,
    );
    final availableAt = taskAvailableAt(
      _item,
      scope.user.prayerConfig,
      widget.day,
    );
    if (available) {
      _unlockTimer?.cancel();
      _unlockTimer = null;
    }

    return Scaffold(
      appBar: AppBar(title: Text('صلاة $name')),
      body: !_loaded
          ? const SizedBox()
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (!_prayed && !_notYet) ...[
                  _question('هل صليت $name؟', theme),
                  if (!available && availableAt != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'متاح عند ${formatPrayerTime(availableAt)}',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: AppColors.of(context).muted,
                        ),
                      ),
                    ),
                  if (man) ...[
                    FilledButton.icon(
                      onPressed: available
                          ? () => _pray(PrayedAt.mosque)
                          : null,
                      icon: const Icon(Icons.mosque_rounded),
                      label: const Text('صليت في المسجد'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: available ? () => _pray(PrayedAt.home) : null,
                      child: const Text('صليت في البيت'),
                    ),
                  ] else
                    FilledButton(
                      onPressed: available ? () => _pray(null) : null,
                      child: const Text('صليت'),
                    ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: available
                        ? () => setState(() => _notYet = true)
                        : null,
                    child: const Text('لم أصلِّ بعد'),
                  ),
                ] else if (!_prayed) ...[
                  _question('ما الذي منعك؟', theme),
                  _obstacles(mosque: false),
                  ..._advice(theme),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: available
                        ? () => _pray(man ? PrayedAt.home : null)
                        : null,
                    child: const Text('صليتها الآن'),
                  ),
                  if (man) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: available
                          ? () => _pray(PrayedAt.mosque)
                          : null,
                      child: const Text('صليتها في المسجد'),
                    ),
                  ],
                ] else if (man && _at == null) ...[
                  _question('أين صليت $name؟', theme),
                  FilledButton.icon(
                    onPressed: () => _pray(PrayedAt.mosque),
                    icon: const Icon(Icons.mosque_rounded),
                    label: const Text('في المسجد'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: () => _pray(PrayedAt.home),
                    child: const Text('في البيت'),
                  ),
                ] else if (man && _at == PrayedAt.home) ...[
                  _question('ما الذي منعك من المسجد؟', theme),
                  _obstacles(mosque: true),
                  ..._advice(theme),
                  ..._report(theme),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('تم'),
                  ),
                ] else ...[
                  _question('تقبّل الله صلاتك', theme),
                  if (man) ..._report(theme),
                  const SizedBox(height: 16),
                  FilledButton(
                    onPressed: () => Navigator.of(context).maybePop(),
                    child: const Text('تم'),
                  ),
                ],
              ],
            ),
    );
  }

  Widget _question(String text, ThemeData theme) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: theme.textTheme.titleLarge,
    ),
  );

  Widget _obstacles({required bool mosque}) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final o in Obstacle.values)
        if (mosque || o != Obstacle.far)
          ChoiceChip(
            label: Text(o.label),
            selected: _obstacle == o,
            onSelected: (_) => _because(o),
          ),
    ],
  );

  List<Widget> _advice(ThemeData theme) => [
    if (_obstacle case final o?) ...[
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(o.advice, style: theme.textTheme.bodyLarge),
              if (o.helpedByAlerts)
                TextButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => PrayerAlertScreen(kind: widget.prayer),
                    ),
                  ),
                  icon: const Icon(Icons.notifications_active_outlined),
                  label: const Text('اضبط تنبيهاتها'),
                ),
            ],
          ),
        ),
      ),
    ],
  ];

  /// The hadith, exactly as stored, with where it is from.
  List<Widget> _report(ThemeData theme) => [
    if (_hadith case final hadith?) ...[
      const SizedBox(height: 16),
      Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                hadith.text,
                style: theme.textTheme.bodyLarge?.copyWith(height: 1.9),
              ),
              const SizedBox(height: 8),
              Text(
                '${hadith.book}، ${hadith.chapter}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: AppColors.of(context).muted,
                ),
              ),
            ],
          ),
        ),
      ),
    ],
  ];
}

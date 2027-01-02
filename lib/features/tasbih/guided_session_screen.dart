/// A timed session for busy hands: the phone says the dhikr at an even pace and
/// counts along, so the person only repeats it. It pauses when left.
library;

import 'dart:async';

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../app/device.dart';
import '../../core/dates.dart';
import '../../data/app_settings.dart';
import '../../data/dhikr_popup.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../data/user_store.dart';
import 'tasbih_logic.dart';

/// Minutes a session can run.
const List<int> _lengths = [1, 3, 5, 10];

/// Seconds between one phrase and the next, never faster than it can be said.
const List<int> _paces = [3, 5, 8];

/// How fast the voice reads.
const List<(double, String)> _rates = [
  (0.75, 'أهدأ'),
  (0.9, 'هادئ'),
  (1, 'عادي'),
  (1.15, 'أسرع'),
];

const String _voiceKey = 'guided_voice';

/// Stored for the reciter; an unset voice means them too.
const String _reciterVoice = 'reciter';
const String _rateKey = 'guided_rate';

class GuidedSessionScreen extends StatefulWidget {
  const GuidedSessionScreen({super.key, required this.phrase});

  final TasbihPhrase phrase;

  @override
  State<GuidedSessionScreen> createState() => _GuidedSessionScreenState();
}

class _GuidedSessionScreenState extends State<GuidedSessionScreen>
    with WidgetsBindingObserver {
  late TasbihPhrase _phrase = widget.phrase == TasbihPhrase.free
      ? TasbihPhrase.subhanAllah
      : widget.phrase;
  int _minutes = 3;
  int _pace = 5;
  bool? _voice;
  List<ArabicVoice> _voices = const [];

  /// The reciter's phrases by their place in [kPopupPhrases], with seconds.
  Map<int, double> _recorded = const {};

  Timer? _timer;
  int _elapsed = 0;
  int _count = 0;

  /// A session is on, counting or paused.
  bool _session = false;

  bool get _running => _timer != null;

  UserStore get _user => AppScope.of(context).user;

  String? get _chosenVoice => _user.setting(_voiceKey);

  double get _rate => double.tryParse(_user.setting(_rateKey) ?? '') ?? 0.9;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _findVoices();
  }

  Future<void> _findVoices() async {
    final recorded = await reciterPhrases(kPopupPhrases.length);
    final found = await hasArabicVoice();
    final voices = found ? await arabicVoices() : const <ArabicVoice>[];
    if (!mounted) return;
    setState(() {
      _recorded = recorded;
      _voice = found;
      _voices = voices;
    });
  }

  /// The reciter's recording of exactly these words, or null.
  int? get _recording {
    final index = kPopupPhrases.indexOf(_phrase.label);
    return _recorded.containsKey(index) ? index : null;
  }

  bool get _byReciter =>
      _recording != null && (_chosenVoice ?? _reciterVoice) == _reciterVoice;

  /// The paces the voice can keep: a phrase is not cut off by the next.
  List<int> get _keptPaces {
    final seconds = _byReciter ? _recorded[_recording]!.ceil() : 0;
    final kept = [
      for (final pace in _paces)
        if (pace >= seconds) pace,
    ];
    return kept.isEmpty ? [_paces.last] : kept;
  }

  /// Seconds between two, as chosen where the voice allows.
  int get _gap => _keptPaces.contains(_pace) ? _pace : _keptPaces.first;

  Future<void> _preview() => _byReciter
      ? recite(_recording!)
      : speak(_phrase.label, voice: _chosenVoice, rate: _rate);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Away from the app nothing is said, so nothing is counted.
    if (state != AppLifecycleState.resumed && _running) setState(_pause);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pause();
    super.dispose();
  }

  bool get _buzzes => _user.setting(kTasbihVibrationSettingKey) != 'off';

  void _say() {
    _count++;
    if (_buzzes) HapticFeedback.lightImpact().ignore();
    if (_byReciter || (_voice ?? false)) unawaited(_preview());
  }

  void _start() {
    setState(() {
      _session = true;
      _elapsed = 0;
      _count = 0;
    });
    _resume();
  }

  void _resume() {
    keepScreenOn(true);
    setState(() {
      _say();
      _timer = Timer.periodic(const Duration(seconds: 1), (_) => _second());
    });
  }

  void _second() {
    // Another screen over this one, from a notification say, stops it too.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      setState(_pause);
      return;
    }
    setState(() => _elapsed++);
    if (_elapsed >= _minutes * 60) {
      _finish();
    } else if (_elapsed % _gap == 0) {
      setState(_say);
    }
  }

  void _pause() {
    if (_timer == null) return;
    _timer!.cancel();
    _timer = null;
    stopSpeaking();
    keepScreenOn(false);
  }

  /// The count is the phone's. It is recorded only if the person says so.
  Future<void> _finish() async {
    setState(() {
      _pause();
      _session = false;
    });
    if (_buzzes) HapticFeedback.vibrate().ignore();
    final scope = AppScope.of(context);
    final count = _count;
    final phrase = _phrase;
    final keep = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('انتهت الجلسة'),
        content: Text(
          'قيل «${phrase.label}» ${arabicDigits(count)} مرة. '
          'إن كنت رددتها، أضفها إلى سجلك.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text('لا تضف'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text('أضف إلى السجل'),
          ),
        ],
      ),
    );
    if (keep == true) {
      await scope.user.addDhikr(
        phrase.id,
        logicalDay(scope.user.prayerConfig, scope.clock()),
        count,
      );
    }
  }

  Future<void> _choose(String key, String value) async {
    await _user.setSetting(key, value);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final left = _minutes * 60 - _elapsed;

    Widget choices<T>(
      String title,
      List<T> values,
      T selected,
      String Function(T) label,
      ValueChanged<T> onPick,
    ) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: theme.textTheme.titleSmall),
        Wrap(
          spacing: 8,
          children: [
            for (final value in values)
              ChoiceChip(
                label: Text(label(value)),
                selected: value == selected,
                onSelected: (_) => onPick(value),
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );

    String voiceName(int i) =>
        'صوت ${arabicDigits(i + 1)}${_voices[i].online ? ' (بالإنترنت)' : ''}';
    final chosen = _voices.any((v) => v.name == _chosenVoice)
        ? _chosenVoice
        : null;

    return Scaffold(
      appBar: AppBar(title: const Text('اذكر معي')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: _session
              ? [
                  const SizedBox(height: 32),
                  Text(
                    _phrase.label,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 16),
                  Semantics(
                    label: 'العدد ${arabicDigits(_count)}',
                    child: Text(
                      arabicDigits(_count),
                      textAlign: TextAlign.center,
                      style: theme.textTheme.displayLarge?.copyWith(
                        fontSize: 80,
                      ),
                    ),
                  ),
                  Text(
                    _running
                        ? 'المتبقي ${arabicDigits('${left ~/ 60}:${'${left % 60}'.padLeft(2, '0')}')}'
                        : 'متوقفة مؤقتًا',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 32),
                  if (!_running)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FilledButton.icon(
                        onPressed: _resume,
                        icon: const Icon(Icons.play_arrow_rounded),
                        label: const Text('أكمل'),
                      ),
                    ),
                  OutlinedButton(
                    onPressed: _finish,
                    child: const Text('إنهاء'),
                  ),
                ]
              : [
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final phrase in TasbihPhrase.values)
                        if (phrase != TasbihPhrase.free)
                          ChoiceChip(
                            label: Text(phrase.label),
                            selected: phrase == _phrase,
                            onSelected: (_) => setState(() => _phrase = phrase),
                          ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  choices(
                    'مدة الجلسة',
                    _lengths,
                    _minutes,
                    (v) => '${arabicDigits(v)} دقيقة',
                    (v) => setState(() => _minutes = v),
                  ),
                  choices(
                    'مرة كل',
                    _keptPaces,
                    _gap,
                    (v) => '${arabicDigits(v)} ثوانٍ',
                    (v) => setState(() => _pace = v),
                  ),
                  if (_voice == true && !_byReciter)
                    choices(
                      'سرعة القراءة',
                      [for (final (rate, _) in _rates) rate],
                      _rate,
                      (v) => _rates.firstWhere((r) => r.$1 == v).$2,
                      (v) => _choose(_rateKey, '$v'),
                    ),
                  if (_voices.length > 1 || _recording != null)
                    DropdownButtonFormField<String>(
                      // Rebuilt when the phrase changes what is on offer.
                      key: ValueKey((_recording, _byReciter)),
                      initialValue: _byReciter ? _reciterVoice : chosen ?? '',
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'الصوت'),
                      items: [
                        if (_recording != null)
                          const DropdownMenuItem(
                            value: _reciterVoice,
                            child: Text('صوت الشيخ حسام حسنين'),
                          ),
                        const DropdownMenuItem(
                          value: '',
                          child: Text('صوت الهاتف'),
                        ),
                        for (var i = 0; i < _voices.length; i++)
                          DropdownMenuItem(
                            value: _voices[i].name,
                            child: Text(voiceName(i)),
                          ),
                      ],
                      onChanged: (v) => _choose(_voiceKey, v ?? ''),
                    ),
                  if (_voice == true || _byReciter)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton.icon(
                        onPressed: () => unawaited(_preview()),
                        icon: const Icon(Icons.volume_up_outlined),
                        label: const Text('جرّب الصوت'),
                      ),
                    ),
                  if (_voice == false && !_byReciter)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        'لا يوجد صوت عربي على الهاتف، فستكون الجلسة باهتزاز فقط.',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _voice == null ? null : _start,
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('ابدأ'),
                  ),
                ],
        ),
      ),
    );
  }
}

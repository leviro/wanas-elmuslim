/// Memorising one hadith in four steps: read it, fill its gaps, put it back in
/// order, then recite it from memory.
library;

import 'package:flutter/services.dart' show HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../data/adhkar_repository.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_calculator.dart';
import '../../theme/app_theme.dart';
import 'memorize.dart';

const List<String> _steps = ['القراءة', 'الفراغات', 'الترتيب', 'التسميع'];

class MemorizeScreen extends StatefulWidget {
  const MemorizeScreen({super.key, required this.hadith, this.review = false});

  final FortyHadith hadith;

  /// Goes straight to reciting.
  final bool review;

  @override
  State<MemorizeScreen> createState() => _MemorizeScreenState();
}

class _MemorizeScreenState extends State<MemorizeScreen> {
  late final String _matn = matnOf(widget.hadith.text);
  int? _step;

  HadithProgress get _progress =>
      decodeProgress(
        AppScope.of(context).user.setting(kNawawiSettingKey),
      )[widget.hadith.number] ??
      const HadithProgress();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Carries on from the step after the last one finished.
    _step ??= widget.review ? 3 : _progress.level.clamp(0, 3);
  }

  Future<void> _save(HadithProgress next) async {
    final user = AppScope.of(context).user;
    final all = decodeProgress(user.setting(kNawawiSettingKey));
    all[widget.hadith.number] = next;
    await user.setSetting(kNawawiSettingKey, encodeProgress(all));
  }

  Future<void> _finishStep() async {
    HapticFeedback.mediumImpact().ignore();
    await _save(_progress.reached(_step! + 1));
    if (mounted) setState(() => _step = _step! + 1);
  }

  Future<void> _recalled(bool known) async {
    final scope = AppScope.of(context);
    final today = logicalDay(scope.user.prayerConfig, scope.clock());
    final next = _progress.recalled(known, today);
    await _save(next);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          known
              ? 'أحسنت. المراجعة القادمة بعد '
                    '${arabicDigits(calendarDaysBetween(today, DateTime.parse(next.due!)))} يوم.'
              : 'لا بأس. أعد قراءته ثم سمّعه.',
        ),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final step = _step!;
    return Scaffold(
      appBar: AppBar(
        title: Text('حفظ الحديث ${arabicDigits(widget.hadith.number)}'),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 6,
                children: [
                  LinearProgressIndicator(value: (step + 1) / _steps.length),
                  Text(
                    '${arabicDigits(step + 1)} من ${arabicDigits(_steps.length)}: '
                    '${_steps[step]}',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            Expanded(
              child: switch (step) {
                0 => _Read(matn: _matn, onDone: _finishStep),
                1 => _Gaps(
                  matn: _matn,
                  seed: widget.hadith.number,
                  onDone: _finishStep,
                ),
                2 => _Order(
                  matn: _matn,
                  seed: widget.hadith.number,
                  onDone: _finishStep,
                ),
                _ => _Recite(matn: _matn, onRecalled: _recalled),
              },
            ),
          ],
        ),
      ),
    );
  }
}

TextStyle? _matnStyle(BuildContext context) =>
    Theme.of(context).textTheme.bodyLarge?.copyWith(fontSize: 21, height: 2.1);

/// The words to work on scroll; what to tap stays at the foot of the screen.
class _StepLayout extends StatelessWidget {
  const _StepLayout({
    required this.children,
    required this.foot,
    this.controller,
  });

  final List<Widget> children;
  final Widget foot;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            controller: controller,
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: children,
            ),
          ),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(
                color: Theme.of(context).colorScheme.outlineVariant,
              ),
            ),
          ),
          child: ConstrainedBox(
            // Long choices scroll on their own, never more than half.
            constraints: BoxConstraints(maxHeight: constraints.maxHeight / 2),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
              child: foot,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Read extends StatelessWidget {
  const _Read({required this.matn, required this.onDone});

  final String matn;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) => _StepLayout(
    foot: SizedBox(
      width: double.infinity,
      child: FilledButton(onPressed: onDone, child: const Text('قرأته')),
    ),
    children: [
      const Text('اقرأه بتأنٍّ مرتين أو ثلاثًا.'),
      const SizedBox(height: 10),
      Text(matn, style: _matnStyle(context)),
    ],
  );
}

class _Gaps extends StatefulWidget {
  const _Gaps({required this.matn, required this.seed, required this.onDone});

  final String matn;
  final int seed;
  final VoidCallback onDone;

  @override
  State<_Gaps> createState() => _GapsState();
}

class _GapsState extends State<_Gaps> {
  late final List<String> _words = wordsOf(widget.matn);
  late final List<int> _blanks = blanksFor(_words.length);
  late final List<int> _choices = [
    for (final i in scrambled(_blanks.length, widget.seed)) _blanks[i],
  ];

  /// On the blank being filled, to keep it in sight.
  final _current = GlobalKey();
  int _filled = 0;
  String? _wrong;

  void _pick(int word) {
    if (_words[word] == _words[_blanks[_filled]]) {
      HapticFeedback.selectionClick().ignore();
      setState(() {
        _filled++;
        _wrong = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final blank = _current.currentContext;
        if (blank != null) {
          Scrollable.ensureVisible(
            blank,
            alignment: 0.5,
            duration: const Duration(milliseconds: 250),
          );
        }
      });
    } else {
      HapticFeedback.heavyImpact().ignore();
      setState(() => _wrong = _words[word]);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final open = _blanks.sublist(_filled).toSet();
    final style = _matnStyle(context);
    return _StepLayout(
      foot: _filled < _blanks.length
          ? Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final word in _choices)
                  if (open.contains(word))
                    ActionChip(
                      label: Text(_words[word]),
                      backgroundColor: _words[word] == _wrong
                          ? scheme.errorContainer
                          : null,
                      onPressed: () => _pick(word),
                    ),
              ],
            )
          : SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: widget.onDone,
                child: const Text('التالي'),
              ),
            ),
      children: [
        const Text('اختر الكلمات بترتيبها.'),
        const SizedBox(height: 10),
        Text.rich(
          TextSpan(
            children: [
              for (var i = 0; i < _words.length; i++)
                if (open.contains(i) && i == _blanks[_filled]) ...[
                  WidgetSpan(
                    alignment: PlaceholderAlignment.baseline,
                    baseline: TextBaseline.alphabetic,
                    // The paragraph scales it already.
                    child: MediaQuery.withNoTextScaling(
                      child: Text(
                        '﹏﹏﹏',
                        key: _current,
                        style: style?.copyWith(color: scheme.primary),
                      ),
                    ),
                  ),
                  const TextSpan(text: ' '),
                ] else
                  TextSpan(
                    text: open.contains(i) ? '﹏﹏﹏ ' : '${_words[i]} ',
                    style: open.contains(i)
                        ? TextStyle(color: scheme.outline)
                        : null,
                  ),
            ],
          ),
          style: style,
        ),
      ],
    );
  }
}

class _Order extends StatefulWidget {
  const _Order({required this.matn, required this.seed, required this.onDone});

  final String matn;
  final int seed;
  final VoidCallback onDone;

  @override
  State<_Order> createState() => _OrderState();
}

class _OrderState extends State<_Order> {
  late final List<String> _pieces = piecesOf(widget.matn);
  late final List<int> _shuffled = scrambled(_pieces.length, widget.seed + 1);
  final _scroll = ScrollController();
  int _placed = 0;
  int? _wrong;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _pick(int piece) {
    if (_pieces[piece] == _pieces[_placed]) {
      HapticFeedback.selectionClick().ignore();
      setState(() {
        _placed++;
        _wrong = null;
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scroll.hasClients) {
          _scroll.animateTo(
            _scroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    } else {
      HapticFeedback.heavyImpact().ignore();
      setState(() => _wrong = piece);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return _StepLayout(
      controller: _scroll,
      foot: _placed == _pieces.length
          ? SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: widget.onDone,
                child: const Text('التالي'),
              ),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final piece in _shuffled)
                  if (piece >= _placed)
                    Card(
                      color: piece == _wrong ? scheme.errorContainer : null,
                      child: ListTile(
                        dense: true,
                        title: Text(
                          _pieces[piece],
                          style: const TextStyle(height: 1.8),
                        ),
                        onTap: () => _pick(piece),
                      ),
                    ),
              ],
            ),
      children: [
        const Text('رتّب العبارات كما وردت.'),
        const SizedBox(height: 10),
        if (_placed > 0)
          Text(_pieces.take(_placed).join(' '), style: _matnStyle(context)),
      ],
    );
  }
}

class _Recite extends StatefulWidget {
  const _Recite({required this.matn, required this.onRecalled});

  final String matn;
  final ValueChanged<bool> onRecalled;

  @override
  State<_Recite> createState() => _ReciteState();
}

class _ReciteState extends State<_Recite> {
  late final List<String> _pieces = piecesOf(widget.matn);
  int _shown = 0;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.of(context).muted;
    final all = _shown == _pieces.length;
    return _StepLayout(
      foot: !all
          ? SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: () => setState(() => _shown++),
                child: const Text('أظهر العبارة'),
              ),
            )
          : Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => widget.onRecalled(false),
                    child: const Text('أحتاج مراجعة'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => widget.onRecalled(true),
                    child: const Text('أتقنته'),
                  ),
                ),
              ],
            ),
      children: [
        const Text('سمّعه من حفظك، وأظهر العبارة بعد قولها.'),
        const SizedBox(height: 10),
        for (var i = 0; i < _pieces.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: i < _shown
                ? Text(_pieces[i], style: _matnStyle(context))
                : Text(
                    '${wordsOf(_pieces[i]).first} …',
                    style: _matnStyle(context)?.copyWith(color: muted),
                  ),
          ),
      ],
    );
  }
}

/// Counting by time: how long one tasbiha takes, set by hand or learnt from a
/// few taps.
library;

import 'package:material_ui/material_ui.dart';

import '../../core/dates.dart';
import '../../data/tasbih.dart';
import '../../data/user_store.dart';
import '../../theme/app_theme.dart';

const double kFastestPace = 0.6;
const double kSlowestPace = 10;

/// Seconds to say each phrase at an unhurried pace, with room to breathe.
const Map<TasbihPhrase, double> _defaults = {
  TasbihPhrase.free: 1.5,
  TasbihPhrase.subhanAllah: 1.3,
  TasbihPhrase.alhamdulillah: 1.3,
  TasbihPhrase.allahuAkbar: 1.3,
  TasbihPhrase.tahlil: 2.0,
  TasbihPhrase.istighfar: 1.5,
  TasbihPhrase.salat: 2.2,
};

String _key(TasbihPhrase phrase) => 'tasbih_pace_${phrase.name}';

double paceFor(UserStore user, TasbihPhrase phrase) =>
    double.tryParse(user.setting(_key(phrase)) ?? '') ?? _defaults[phrase]!;

/// The pace of taps made along with the tasbih: the middle gap between them,
/// with a tenth to spare so the count does not run ahead. Null with too few.
double? paceFromTaps(List<Duration> taps) {
  if (taps.length < 3) return null;
  final gaps = [
    for (var i = 1; i < taps.length; i++)
      (taps[i] - taps[i - 1]).inMilliseconds,
  ]..sort();
  final middle = gaps.length.isOdd
      ? gaps[gaps.length ~/ 2]
      : (gaps[gaps.length ~/ 2 - 1] + gaps[gaps.length ~/ 2]) / 2;
  final seconds = (middle * 1.1 / 100).round() / 10;
  return seconds.clamp(kFastestPace, kSlowestPace);
}

String formatPace(double seconds) =>
    '${arabicDigits(seconds.toStringAsFixed(1)).replaceAll('.', '٫')} ث';

/// Chooses the pace for [phrase]; answers with it when counting should start.
Future<double?> choosePace(
  BuildContext context, {
  required UserStore user,
  required TasbihPhrase phrase,
}) => showModalBottomSheet<double>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => _PaceSheet(user: user, phrase: phrase),
);

class _PaceSheet extends StatefulWidget {
  const _PaceSheet({required this.user, required this.phrase});

  final UserStore user;
  final TasbihPhrase phrase;

  @override
  State<_PaceSheet> createState() => _PaceSheetState();
}

class _PaceSheetState extends State<_PaceSheet> {
  late double _pace = paceFor(widget.user, widget.phrase);
  final _watch = Stopwatch()..start();

  /// Taps while learning the person's pace; null when not learning.
  List<Duration>? _taps;

  static const int _wanted = 5;

  void _set(double pace) => setState(
    () => _pace = (pace.clamp(kFastestPace, kSlowestPace) * 10).round() / 10,
  );

  void _tap() {
    final taps = [...?_taps, _watch.elapsed];
    if (taps.length < _wanted) {
      setState(() => _taps = taps);
      return;
    }
    setState(() {
      _pace = paceFromTaps(taps) ?? _pace;
      _taps = null;
    });
  }

  Future<void> _start() async {
    final navigator = Navigator.of(context);
    await widget.user.setSetting(_key(widget.phrase), '$_pace');
    navigator.pop(_pace);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: AppColors.of(context).muted,
    );
    final taps = _taps;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Text('العدّ بالوقت', style: theme.textTheme.titleMedium),
            Text(
              'تُحسب تسبيحة كل ${formatPace(_pace)}، وأنت تقولها دون ضغط.',
              style: muted,
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 16,
              children: [
                IconButton.outlined(
                  tooltip: 'أبطأ',
                  icon: const Icon(Icons.add_rounded),
                  onPressed: () => _set(_pace + 0.1),
                ),
                Text(formatPace(_pace), style: theme.textTheme.headlineSmall),
                IconButton.outlined(
                  tooltip: 'أسرع',
                  icon: const Icon(Icons.remove_rounded),
                  onPressed: () => _set(_pace - 0.1),
                ),
              ],
            ),
            if (taps == null)
              OutlinedButton.icon(
                onPressed: () => setState(() => _taps = const []),
                icon: const Icon(Icons.touch_app_outlined),
                label: const Text('اضبطه على سرعتي'),
              )
            else
              FilledButton.tonal(
                onPressed: _tap,
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(96),
                ),
                child: Text(
                  'سبّح واضغط مع كل «${widget.phrase == TasbihPhrase.free ? 'تسبيحة' : widget.phrase.label}»\n'
                  '${arabicDigits(taps.length)} من ${arabicDigits(_wanted)}',
                  textAlign: TextAlign.center,
                ),
              ),
            FilledButton.icon(
              onPressed: taps == null ? _start : null,
              icon: const Icon(Icons.play_arrow_rounded),
              label: const Text('ابدأ العدّ'),
            ),
          ],
        ),
      ),
    );
  }
}

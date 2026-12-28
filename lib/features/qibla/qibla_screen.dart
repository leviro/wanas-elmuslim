/// Which way to face. The bearing comes from the prayer place, the live needle
/// from the phone's compass.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart' show EventChannel, HapticFeedback;
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../core/dates.dart';
import '../../core/platform.dart';
import '../../data/app_settings.dart';
import '../../data/prayer/prayer_config.dart';
import '../../data/prayer/qibla.dart';
import '../../theme/app_theme.dart';
import '../prayer/prayer_screen.dart';
import '../prayer/use_my_location.dart';

const EventChannel _compass = EventChannel('wanas/compass');

/// Within this many degrees counts as facing the qibla.
const double _aligned = 4;

class QiblaScreen extends StatefulWidget {
  const QiblaScreen({super.key});

  @override
  State<QiblaScreen> createState() => _QiblaScreenState();
}

class _QiblaScreenState extends State<QiblaScreen> {
  AppScope? _scope;
  PrayerPlace? _place;
  StreamSubscription<dynamic>? _readings;
  double? _heading;
  bool _poor = false;
  bool _wasAligned = false;

  /// iOS has no compass code of its own yet, so it shows the bearing only.
  bool _noCompass = isIos;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scope = AppScope.of(context);
    if (scope.user != _scope?.user) {
      _scope?.user.removeListener(_follow);
      scope.user.addListener(_follow);
    }
    _scope = scope;
    _follow();
  }

  @override
  void dispose() {
    _scope?.user.removeListener(_follow);
    _readings?.cancel();
    super.dispose();
  }

  /// Starts the compass again when the place changes.
  Future<void> _follow() async {
    final place = _scope!.user.prayerConfig.place;
    if (place == _place) return;
    setState(() => _place = place);
    if (isIos) return;
    // The old stream must be closed before the next opens on the channel.
    await _readings?.cancel();
    if (!mounted || place != _place) return;
    _readings = _compass
        .receiveBroadcastStream({
          'latitude': place.latitude,
          'longitude': place.longitude,
        })
        .listen(_read, onError: (_) => setState(() => _noCompass = true));
  }

  void _read(dynamic event) {
    final reading = event as Map<Object?, Object?>;
    final heading = reading['heading']! as double;
    final turn = turnTo(_bearing, heading);
    final aligned = turn.abs() <= _aligned;
    // Not while another screen, such as choosing the place, covers this one.
    if (aligned &&
        !_wasAligned &&
        (ModalRoute.of(context)?.isCurrent ?? true)) {
      HapticFeedback.mediumImpact().ignore();
    }
    setState(() {
      _heading = heading;
      _poor = reading['poor']! as bool;
      _wasAligned = aligned;
    });
  }

  double get _bearing => qiblaBearing(_place!.latitude, _place!.longitude);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final place = _place!;
    final bearing = _bearing;
    final heading = _noCompass ? null : _heading;
    final turn = heading == null ? null : turnTo(bearing, heading);
    final aligned = turn != null && turn.abs() <= _aligned;
    final chosen = _scope!.user.setting('prayer') != null;

    final instruction = switch (turn) {
      null when _noCompass => 'لا توجد بوصلة، استعن باتجاه الشمال',
      null => 'جارٍ قراءة البوصلة',
      _ when aligned => 'أنت مستقبل القبلة',
      > 0 => 'استدر يمينًا ${arabicDigits(turn.abs().round())}°',
      _ => 'استدر يسارًا ${arabicDigits(turn.abs().round())}°',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('القبلة')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _Dial(
                    heading: heading,
                    bearing: bearing,
                    aligned: aligned,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Semantics(
              liveRegion: aligned,
              child: Text(
                instruction,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleLarge?.copyWith(
                  color: aligned ? scheme.primary : scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'القبلة ${arabicDigits(bearing.round())}° من الشمال',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(color: extra.muted),
            ),
            const SizedBox(height: 2),
            Text(
              'المسافة إلى الكعبة نحو '
              '${arabicDigits(kaabaDistanceKm(place.latitude, place.longitude).round())} كم',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: extra.muted),
            ),
            if (!_noCompass) ...[
              const SizedBox(height: 10),
              Text(
                _poor
                    ? 'دقة البوصلة ضعيفة. حرّك الهاتف على شكل رقم ${arabicDigits(8)}.'
                    : 'ضع الهاتف مستويًا بعيدًا عن المعادن والمغناطيس.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: _poor ? scheme.error : extra.muted,
                ),
              ),
            ],
            const SizedBox(height: 16),
            if (!chosen)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FilledButton.icon(
                  onPressed: () => useMyLocation(context),
                  icon: const Icon(Icons.my_location_outlined),
                  label: const Text('استخدم موقعي'),
                ),
              ),
            Card(
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: Text(place.name),
                subtitle: Text(
                  chosen ? 'موقع مواقيت الصلاة' : 'لم تحدد موقعك بعد',
                ),
                trailing: const Text('تغيير'),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const PrayerScreen()),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A compass face that turns under a fixed mark at the top, which is where the
/// phone points. Without a compass the top is north.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.heading,
    required this.bearing,
    required this.aligned,
  });

  final double? heading;
  final double bearing;
  final bool aligned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final extra = AppColors.of(context);
    final facing = heading;
    final mark = aligned ? scheme.primary : extra.accent;

    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = constraints.biggest.shortestSide;
          final radius = size / 2 - 14;
          final angle = (bearing - (facing ?? 0)) * math.pi / 180;
          return Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: _FacePainter(
                  heading: facing ?? 0,
                  turn: facing == null || aligned ? 0 : turnTo(bearing, facing),
                  aligned: aligned,
                  face: scheme.surfaceContainerLow,
                  ring: aligned ? scheme.primary : scheme.outlineVariant,
                  tick: scheme.outline,
                  north: scheme.primary,
                  arc: extra.accent,
                  letters: theme.textTheme.titleMedium!,
                  numbers: theme.textTheme.labelSmall!.copyWith(
                    color: extra.muted,
                  ),
                ),
              ),
              Transform.translate(
                offset:
                    Offset(math.sin(angle), -math.cos(angle)) * (radius - 60),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: mark,
                  ),
                  child: Icon(
                    Icons.mosque_rounded,
                    size: 24,
                    color: scheme.surface,
                  ),
                ),
              ),
              MediaQuery.withNoTextScaling(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${arabicDigits((facing ?? bearing).round() % 360)}°',
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    Text(
                      facing == null ? 'القبلة' : 'اتجاهك',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: extra.muted,
                      ),
                    ),
                  ],
                ),
              ),
              Align(
                alignment: Alignment.topCenter,
                child: Icon(
                  Icons.arrow_drop_down_rounded,
                  size: 40,
                  color: scheme.primary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _FacePainter extends CustomPainter {
  _FacePainter({
    required this.heading,
    required this.turn,
    required this.aligned,
    required this.face,
    required this.ring,
    required this.tick,
    required this.north,
    required this.arc,
    required this.letters,
    required this.numbers,
  });

  final double heading;

  /// Degrees still to turn, drawn as an arc from the top mark.
  final double turn;
  final bool aligned;
  final Color face;
  final Color ring;
  final Color tick;
  final Color north;
  final Color arc;
  final TextStyle letters;
  final TextStyle numbers;

  static const Map<int, String> _cardinals = {
    0: 'ش',
    90: 'ق',
    180: 'ج',
    270: 'غ',
  };

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 14;
    canvas.drawCircle(center, radius, Paint()..color = face);
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = aligned ? 4 : 1.2
        ..color = ring,
    );

    Offset at(num degrees, double distance) {
      final angle = (degrees - heading) * math.pi / 180;
      return center + Offset(math.sin(angle), -math.cos(angle)) * distance;
    }

    for (var degrees = 0; degrees < 360; degrees += 5) {
      final major = degrees % 30 == 0;
      canvas.drawLine(
        at(degrees, radius - 4),
        at(degrees, radius - (major ? 13 : 9)),
        Paint()
          ..color = tick.withValues(alpha: major ? 1 : 0.45)
          ..strokeWidth = major ? 2 : 1,
      );
    }

    for (var degrees = 0; degrees < 360; degrees += 30) {
      final letter = _cardinals[degrees];
      final text = TextPainter(
        text: TextSpan(
          text: letter ?? arabicDigits(degrees),
          style: letter == null
              ? numbers
              : letters.copyWith(
                  color: degrees == 0 ? north : null,
                  fontWeight: FontWeight.w700,
                ),
        ),
        textDirection: TextDirection.rtl,
      )..layout();
      text.paint(
        canvas,
        at(degrees, radius - 27) - Offset(text.width / 2, text.height / 2),
      );
      text.dispose();
    }

    if (turn != 0) {
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius - 42),
        -math.pi / 2,
        turn * math.pi / 180,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = arc.withValues(alpha: 0.55),
      );
    }
  }

  @override
  bool shouldRepaint(_FacePainter old) =>
      old.heading != heading ||
      old.turn != turn ||
      old.aligned != aligned ||
      old.face != face ||
      old.ring != ring;
}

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
                constraints: const BoxConstraints(maxWidth: 300),
                child: AspectRatio(
                  aspectRatio: 1,
                  child: _Dial(
                    // Without a compass the top of the dial is north.
                    heading: heading ?? 0,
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

/// North and the Kaaba turn under a fixed mark at the top, which is where the
/// phone points.
class _Dial extends StatelessWidget {
  const _Dial({
    required this.heading,
    required this.bearing,
    required this.aligned,
  });

  final double heading;
  final double bearing;
  final bool aligned;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = AppColors.of(context).accent;

    // Placed round the dial, drawn upright.
    Widget at(double degrees, Widget child) {
      final angle = degrees * math.pi / 180;
      return Transform.rotate(
        angle: angle,
        child: Align(
          alignment: Alignment.topCenter,
          child: Transform.rotate(angle: -angle, child: child),
        ),
      );
    }

    return ExcludeSemantics(
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: const EdgeInsets.all(18),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: scheme.surfaceContainerLow,
                border: Border.all(
                  color: aligned ? scheme.primary : scheme.outlineVariant,
                  width: aligned ? 4 : 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(10),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    at(-heading, Text('ش', style: theme.textTheme.titleMedium)),
                    at(
                      bearing - heading,
                      Padding(
                        padding: const EdgeInsets.only(top: 30),
                        child: Icon(
                          Icons.mosque_rounded,
                          size: 48,
                          color: aligned ? scheme.primary : accent,
                        ),
                      ),
                    ),
                    Center(
                      child: Icon(
                        Icons.circle,
                        size: 10,
                        color: scheme.outline,
                      ),
                    ),
                  ],
                ),
              ),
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
      ),
    );
  }
}

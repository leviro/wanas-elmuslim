/// The sky at each part of the day, painted behind the prayer cards so each
/// time looks like itself: dawn, morning, noon, golden afternoon, sunset and a
/// starry night.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../data/prayer/prayer_calculator.dart';
import '../data/prayer/prayer_kind.dart';

enum Sky {
  night([Color(0xFF070D22), Color(0xFF14244C), Color(0xFF253A6B)], false),
  dawn([Color(0xFF17244C), Color(0xFF515D92), Color(0xFFC98C9C)], false),
  sunrise([Color(0xFF8CC6EE), Color(0xFFF7C9A0), Color(0xFFF5A66D)], true),
  noon([Color(0xFF62ABE9), Color(0xFF9BCDF3), Color(0xFFD8EEFB)], true),
  afternoon([Color(0xFF9CC9EA), Color(0xFFF6D08A), Color(0xFFEFA957)], true),
  sunset([Color(0xFF34234F), Color(0xFF8C3C62), Color(0xFFC96A45)], false);

  const Sky(this.colors, this.bright);

  /// Top to bottom.
  final List<Color> colors;

  /// A daytime sky, written on in dark ink.
  final bool bright;

  Color get onColor =>
      bright ? const Color(0xFF0E1D3A) : const Color(0xFFFFFFFF);

  Color get highlight =>
      bright ? const Color(0xFF6E2C0B) : const Color(0xFFFFD29A);

  /// Behind small text placed on the sky.
  Color get panel => bright ? const Color(0x73FFFFFF) : const Color(0x47000000);

  bool get hasMoon => this == night || this == dawn;

  /// The sky a prayer time belongs to.
  static Sky of(PrayerKind kind) => switch (kind) {
    PrayerKind.fajr => dawn,
    PrayerKind.sunrise => sunrise,
    PrayerKind.dhuhr => noon,
    PrayerKind.asr => afternoon,
    PrayerKind.maghrib => sunset,
    PrayerKind.isha => night,
  };

  /// The sky outside at [now], on the day whose times are [day].
  static Sky at(DateTime now, PrayerDay day) {
    DateTime time(PrayerKind kind) => day.times[kind]!;
    const half = Duration(minutes: 30);
    if (now.isBefore(time(PrayerKind.fajr))) return night;
    if (now.isBefore(time(PrayerKind.sunrise))) return dawn;
    if (now.isBefore(
      time(PrayerKind.sunrise).add(const Duration(minutes: 80)),
    )) {
      return sunrise;
    }
    if (now.isBefore(time(PrayerKind.asr))) return noon;
    if (now.isBefore(time(PrayerKind.maghrib).subtract(half))) {
      return afternoon;
    }
    if (now.isBefore(time(PrayerKind.maghrib).add(half))) return sunset;
    return night;
  }

  /// How far the sun (or moon) has gone from rising to setting, 0 to 1.
  static double travel(DateTime now, PrayerDay day) {
    final rise = day.times[PrayerKind.sunrise]!;
    final set = day.times[PrayerKind.maghrib]!;
    double share(DateTime from, DateTime to) =>
        (now.difference(from).inSeconds / to.difference(from).inSeconds).clamp(
          0.0,
          1.0,
        );
    if (!now.isBefore(rise) && now.isBefore(set)) return share(rise, set);
    // The night runs from one sunset to the next sunrise.
    final dayLength = set.difference(rise);
    final night = const Duration(hours: 24) - dayLength;
    final from = now.isBefore(rise)
        ? set.subtract(const Duration(hours: 24))
        : set;
    return share(from, from.add(night));
  }
}

/// The small sign of each time.
IconData prayerIcon(PrayerKind kind) => switch (kind) {
  PrayerKind.fajr => Icons.wb_twilight_rounded,
  PrayerKind.sunrise => Icons.wb_sunny_outlined,
  PrayerKind.dhuhr => Icons.light_mode_rounded,
  PrayerKind.asr => Icons.wb_cloudy_outlined,
  PrayerKind.maghrib => Icons.nights_stay_outlined,
  PrayerKind.isha => Icons.bedtime_rounded,
};

/// Fills its box with [sky]: the sun or crescent at [travel] along its arc,
/// stars or clouds, and with [skyline] a mosque on the horizon.
class SkyPainter extends CustomPainter {
  const SkyPainter(
    this.sky, {
    this.travel = 0.5,
    this.skyline = false,
    this.body,
  });

  final Sky sky;
  final double travel;
  final bool skyline;

  /// Fixed place of the sun or moon as a fraction of the box, instead of the
  /// arc. Used by small cards.
  final Offset? body;

  static const double _moonGlow = 1.8;
  static const double _sunGlow = 2.6;

  /// The sun or moon in a box of [size]: where it is, how large, and how far its
  /// glow reaches. The glow stays below the top edge, which would cut it flat.
  ({Offset centre, double radius, double reach}) bodyIn(Size size) {
    final radius = size.height < 120 ? size.height * 0.17 : 17.0;
    final reach = radius * (sky.hasMoon ? _moonGlow : _sunGlow);
    final at = body;
    // Without a fixed place it follows its arc, right to left as the page
    // reads, across the side that has no text.
    final centre = at != null
        ? Offset(size.width * at.dx, math.max(size.height * at.dy, reach))
        : Offset(
            size.width * (0.40 - 0.28 * travel),
            126 - 40 * math.sin(math.pi * travel),
          );
    return (centre: centre, radius: radius, reach: reach);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final box = Offset.zero & size;
    canvas.drawRect(
      box,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: sky.colors,
        ).createShader(box),
    );

    final small = size.height < 120;
    final (:centre, :radius, reach: _) = bodyIn(size);

    if (!sky.bright) _stars(canvas, size, small ? 14 : 46);
    if (sky.hasMoon) {
      _moon(canvas, centre, radius);
    } else {
      _sun(canvas, centre, radius);
    }
    if (sky.bright && !small) {
      _cloud(canvas, Offset(size.width * 0.06, 132), 0.9);
      _cloud(canvas, Offset(size.width * 0.34, 70), 0.6);
    }
    if (skyline) _skyline(canvas, size);
  }

  void _stars(Canvas canvas, Size size, int count) {
    // The same seed each time, so the stars stay where they are.
    final random = math.Random(7);
    final paint = Paint();
    for (var i = 0; i < count; i++) {
      final at = Offset(
        random.nextDouble() * size.width,
        random.nextDouble() * size.height * 0.75,
      );
      paint.color = Color.fromRGBO(
        255,
        255,
        255,
        0.25 + random.nextDouble() / 2,
      );
      canvas.drawCircle(at, 0.5 + random.nextDouble(), paint);
    }
  }

  void _sun(Canvas canvas, Offset centre, double radius) {
    final core = switch (sky) {
      Sky.sunset => const Color(0xFFFFC46B),
      Sky.afternoon => const Color(0xFFFFE08A),
      _ => const Color(0xFFFFF0B8),
    };
    for (final (scale, alpha) in const [(_sunGlow, 0.14), (1.7, 0.26)]) {
      canvas.drawCircle(
        centre,
        radius * scale,
        Paint()..color = core.withValues(alpha: alpha),
      );
    }
    canvas.drawCircle(centre, radius, Paint()..color = core);
  }

  void _moon(Canvas canvas, Offset centre, double radius) {
    canvas.drawCircle(
      centre,
      radius * _moonGlow,
      Paint()..color = const Color(0x1FFFF3D6),
    );
    final crescent = Path.combine(
      PathOperation.difference,
      Path()..addOval(Rect.fromCircle(center: centre, radius: radius)),
      Path()..addOval(
        Rect.fromCircle(
          center: centre.translate(radius * 0.55, -radius * 0.3),
          radius: radius * 0.9,
        ),
      ),
    );
    canvas.drawPath(crescent, Paint()..color = const Color(0xFFFFF3D6));
  }

  void _cloud(Canvas canvas, Offset at, double scale) {
    final cloud = Path()
      ..addOval(Rect.fromCircle(center: at, radius: 11 * scale))
      ..addOval(
        Rect.fromCircle(
          center: at.translate(14 * scale, -7 * scale),
          radius: 14 * scale,
        ),
      )
      ..addOval(
        Rect.fromCircle(
          center: at.translate(30 * scale, 0),
          radius: 10 * scale,
        ),
      )
      ..addRect(Rect.fromLTWH(at.dx, at.dy, 30 * scale, 11 * scale));
    canvas.drawPath(cloud, Paint()..color = const Color(0x8CFFFFFF));
  }

  /// The room the skyline needs at the bottom of its card.
  static const double skylineHeight = 34;

  /// A dome between two minarets, faint along the bottom edge.
  void _skyline(Canvas canvas, Size size) {
    final ground = size.height;
    final x = size.width * 0.16;
    final paint = Paint()
      ..color = (sky.bright ? const Color(0xFF0E1D3A) : const Color(0xFF000000))
          .withValues(alpha: sky.bright ? 0.2 : 0.42);
    // The ground, rising gently under the mosque.
    canvas.drawPath(
      Path()
        ..moveTo(0, ground)
        ..lineTo(0, ground - 7)
        ..quadraticBezierTo(x, ground - 15, x * 2.2, ground - 7)
        ..quadraticBezierTo(size.width * 0.7, ground, size.width, ground - 9)
        ..lineTo(size.width, ground)
        ..close(),
      paint,
    );
    // Drawn 90 tall, shown at half that.
    canvas
      ..save()
      ..translate(x, ground)
      ..scale(0.55)
      ..translate(-x, -ground);
    final shape = Path()
      // Prayer hall and dome.
      ..addRect(Rect.fromLTRB(x - 30, ground - 44, x + 30, ground - 8))
      ..moveTo(x - 24, ground - 44)
      ..cubicTo(x - 28, ground - 66, x - 6, ground - 68, x, ground - 80)
      ..cubicTo(x + 6, ground - 68, x + 28, ground - 66, x + 24, ground - 44)
      ..close();
    for (final side in const [-44.0, 44.0]) {
      shape
        ..addRect(
          Rect.fromLTRB(x + side - 4, ground - 76, x + side + 4, ground - 8),
        )
        ..moveTo(x + side - 6, ground - 76)
        ..lineTo(x + side, ground - 90)
        ..lineTo(x + side + 6, ground - 76)
        ..close();
    }
    canvas.drawPath(shape, paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(SkyPainter old) =>
      old.sky != sky ||
      old.travel != travel ||
      old.skyline != skyline ||
      old.body != body;
}

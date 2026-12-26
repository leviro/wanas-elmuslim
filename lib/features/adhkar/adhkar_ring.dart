/// Lightweight animated circular progress ring respecting reduced motion.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class AdhkarProgressRing extends StatelessWidget {
  const AdhkarProgressRing({
    super.key,
    required this.value,
    required this.size,
    required this.strokeWidth,
    required this.progressColor,
    required this.trackColor,
    this.fillColor,
    this.child,
  });

  final double value;
  final double size;
  final double strokeWidth;
  final Color progressColor;
  final Color trackColor;
  final Color? fillColor;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    final clamped = value.clamp(0.0, 1.0);

    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(end: clamped),
        duration: duration,
        curve: Curves.easeOutCubic,
        builder: (context, animatedValue, builtChild) => CustomPaint(
          painter: _RingPainter(
            value: animatedValue,
            strokeWidth: strokeWidth,
            progressColor: progressColor,
            trackColor: trackColor,
            fillColor: fillColor,
          ),
          child: Center(child: builtChild),
        ),
        child: child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.value,
    required this.strokeWidth,
    required this.progressColor,
    required this.trackColor,
    this.fillColor,
  });

  final double value;
  final double strokeWidth;
  final Color progressColor;
  final Color trackColor;
  final Color? fillColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    if (fillColor != null) {
      canvas.drawCircle(
        center,
        radius - strokeWidth * 0.25,
        Paint()..color = fillColor!,
      );
    }

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth,
    );

    if (value <= 0) return;
    final rect = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      rect,
      -math.pi / 2,
      math.pi * 2 * value,
      false,
      Paint()
        ..color = progressColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter old) =>
      old.value != value ||
      old.strokeWidth != strokeWidth ||
      old.progressColor != progressColor ||
      old.trackColor != trackColor ||
      old.fillColor != fillColor;
}

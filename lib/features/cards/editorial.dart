part of 'card_art.dart';

enum Editorial implements CardArt {
  friday(_cream),
  newborn(Color(0xFFFDF7F2)),
  graduation(_navy);

  const Editorial(this.paper);
  final Color paper;
  @override
  Color get ink => this == graduation ? _cream : _navy;
  @override
  CardLayout get layout => CardLayout.poster;

  @override
  void paint(Canvas c, {bool rule = true}) {
    final light = this != graduation;
    c.drawRect(_card, _fill(paper));
    void overlay(Path path, Color color) {
      c.drawPath(
        path,
        // See-through, so where the shapes cross they still mix.
        _fill(color.withValues(alpha: color.a * (light ? .72 : .92))),
      );
    }

    final wire = _metal(const Rect.fromLTWH(0, 0, 230, 198), .9);
    switch (this) {
      case friday:
        _halo(c, const Offset(75, 24), 194, light: true);
        overlay(_circle(const Offset(68, 31), 135), _amber);
        final horizon = Path()
          ..moveTo(-8, 202)
          ..quadraticBezierTo(89, 205, 247, 78)
          ..quadraticBezierTo(111, 33, -8, 104)
          ..close();
        overlay(horizon, const Color(0xFF7C927E));
        overlay(
          _circle(const Offset(-28, 43), 144),
          _navy.withValues(alpha: .87),
        );
        c.drawCircle(const Offset(65, 31), 152, wire);
      case newborn:
        for (final (angle, color) in [
          (.34, _amber),
          (.82, const Color(0xFFE6C2B5)),
          (1.29, const Color(0xFFE6C2B5)),
        ]) {
          c.save();
          c.translate(-19, -27);
          c.rotate(angle);
          final petal = Path()
            ..moveTo(0, 0)
            ..cubicTo(75, -100, 200, -50, 240, 0)
            ..cubicTo(170, 81, 48, 68, 0, 0)
            ..close();
          overlay(petal, color);
          c.drawPath(
            Path()
              ..moveTo(0, 0)
              ..quadraticBezierTo(163, 21, angle > 1 ? 241 : 271, -9),
            wire,
          );
          c.restore();
        }
      case graduation:
        for (var i = 0; i < 4; i++) {
          final x = i * 51.0;
          final step = Path()
            ..moveTo(x - 57, 191)
            ..relativeLineTo(60, 0)
            ..lineTo(x + 68, 145 - i * 39)
            ..relativeLineTo(-60, 0)
            ..close();
          overlay(step, const [_clay, Color(0xFFB77B48), _amber, _cream][i]);
        }
        c.drawLine(const Offset(-10, 182), const Offset(231, 22), wire);
        _spark(c, const Offset(254, 28), 14);
    }
    _spark(c, const Offset(322, 38), 6, light: light);
    if (rule) {
      c.drawLine(
        const Offset(32, 378),
        const Offset(328, 378),
        _stroke(ink.withValues(alpha: .2), .75),
      );
    }
  }
}

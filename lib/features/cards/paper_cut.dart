part of 'card_art.dart';

enum PaperCut implements CardArt {
  ramadan(Color(0xFF16233B), Color(0xFF223659), Color(0xFF344E78)),
  fitr(Color(0xFFFBF6EE), Color(0xFFF2DFC4), Color(0xFFC4784B)),
  newborn(Color(0xFFFAF5EC), Color(0xFFEFE4D2), Color(0xFF8FA89B));

  const PaperCut(this.deck, this.middle, this.back);
  final Color deck, middle, back;

  @override
  CardLayout get layout => CardLayout.paper;
  @override
  Color get ink => this == ramadan ? _cream : _navy;

  @override
  void paint(Canvas c, {bool rule = true}) {
    final sky = this == fitr
        ? const [Color(0xFFFFB281), _light, _cream]
        : [deck, back, middle];
    c.drawRect(_card, _vertical(const Rect.fromLTWH(0, 0, 360, 220), sky));
    switch (this) {
      case ramadan:
        _plane(c, _clouds(117), back);
        _plane(c, _dune(161, 81, 226), middle);
        _lantern(c, 188, 109, 1.22);
        for (final at in [
          const Offset(103, 69),
          const Offset(265, 92),
          const Offset(243, 41),
        ]) {
          _spark(c, at, 5);
        }
        _plane(c, _dune(157, 261, 106), back);
        _plane(c, _dune(180, 128, 244), middle);
        _halo(c, const Offset(187, 177), 67);
      case fitr:
        _sun(c, const Offset(180, 167), 53);
        for (var i = 0; i < 3; i++) {
          final radius = 98.0 + i * 26;
          final opening = Path();
          for (var j = 0; j < 12; j++) {
            final angle = (j + .5) * _turn / 12;
            final at =
                const Offset(180, 153) + Offset.fromDirection(angle, radius);
            if (j == 0) {
              opening.moveTo(at.dx, at.dy);
            } else {
              opening.arcToPoint(at, radius: Radius.circular(radius * .32));
            }
          }
          opening.arcToPoint(
            const Offset(180, 153) + Offset.fromDirection(_turn / 24, radius),
            radius: Radius.circular(radius * .32),
          );
          opening.close();
          final cut = Path.combine(
            PathOperation.difference,
            Path()..addRect(_card.inflate(3)),
            opening,
          );
          _plane(c, cut, [back, _amber, middle][i]);
        }
        for (final (x, y, r) in [
          (140.0, 108.0, 11.0),
          (187.0, 77.0, 6.0),
          (231.0, 119.0, 9.0),
        ]) {
          _spark(c, Offset(x, y), r, light: true);
        }
        _plane(c, _dune(174, 126, 238), middle);
        _plane(c, _dune(184, 252, 125), back);
      case newborn:
        _crescent(c, const Offset(179, 91), 39, light: true);
        for (final (x, y) in [(93.0, 81.0), (217.0, 56.0), (277.0, 78.0)]) {
          c.drawLine(Offset(x, 0), Offset(x, y), _stroke(_clay, .6));
          _spark(c, Offset(x, y), 9, light: true);
        }
        _plane(c, _clouds(144), back);
        _plane(c, _clouds(164, reverse: true), const Color(0xFFD8B88C));
        _plane(c, _clouds(190), middle);
    }
    _plane(c, _dune(222, 201, 201), deck);
    if (rule) _divider(c, 323, 40);
  }
}

Path _dune(double y, double first, double second) => Path()
  ..moveTo(-4, y)
  ..cubicTo(129, first, 234, second, 364, y)
  ..lineTo(364, 454)
  ..lineTo(-4, 454)
  ..close();

Path _clouds(double y, {bool reverse = false}) {
  final path = Path()
    ..moveTo(-5, y - 59)
    ..quadraticBezierTo(53, y - 63, 60, y - 18)
    ..quadraticBezierTo(103, y - 47, 130, y + 2)
    ..quadraticBezierTo(164, y - 20, 198, y + 9)
    ..quadraticBezierTo(220, y - 37, 256, y - 19)
    ..quadraticBezierTo(288, y - 69, 327, y - 47)
    ..quadraticBezierTo(355, y - 71, 365, y - 65)
    ..lineTo(365, 454)
    ..lineTo(-5, 454)
    ..close();
  if (!reverse) return path;
  final mirror = Matrix4.diagonal3Values(-1, 1, 1);
  return path.transform(mirror.storage).shift(const Offset(360, 0));
}

void _plane(Canvas c, Path path, Color tone) {
  _shadow(c, path, 10, 18, const Color(0x20122240));
  _shadow(c, path, 2, 4, const Color(0x32122240));
  c.drawPath(
    path,
    _vertical(path.getBounds(), [Color.lerp(tone, Colors.white, .055)!, tone]),
  );
  c.drawPath(path, _stroke(const Color(0x73FFFFFF), .8));
}

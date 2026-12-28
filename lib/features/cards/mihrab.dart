part of 'card_art.dart';

enum Mihrab implements CardArt {
  ramadan(_navy, [Color(0xFF0A1429), Color(0xFF1E3A63), Color(0xFF506888)]),
  adha(Color(0xFF0D261F), [
    Color(0xFF163F33),
    Color(0xFF437362),
    Color(0xFFFFC472),
  ]),
  hajj(Color(0xFF1E1812), [
    Color(0xFF382A1A),
    Color(0xFFAE6D3C),
    Color(0xFFFFDDA0),
  ]),
  newYear(_navy, [Color(0xFF1C345C), Color(0xFF815669), _clay, _amber]);

  const Mihrab(this.base, this.sky);
  final Color base;
  final List<Color> sky;

  @override
  CardLayout get layout => CardLayout.mihrab;
  @override
  Color get ink => _cream;

  Path _arch(double inset) {
    final left = 52 + inset;
    final right = 360 - left;
    final top = 34 + inset;
    final path = Path()..moveTo(left, 242 - inset);
    if (this == hajj) {
      path
        ..lineTo(left, 183)
        ..cubicTo(left - 42, 91, 102, top, 180, top)
        ..cubicTo(258, top, right + 42, 91, right, 183);
    } else {
      path
        ..lineTo(left, 124)
        ..cubicTo(left, 68, 147, 55 + inset, 180, top)
        ..cubicTo(213, 55 + inset, right, 68, right, 124);
    }
    return path
      ..lineTo(right, 242 - inset)
      ..close();
  }

  @override
  void paint(Canvas c, {bool rule = true}) {
    c.drawRect(
      _card,
      _vertical(_card, [
        Color.lerp(base, Colors.black, .28)!,
        base,
        Color.lerp(base, Colors.black, .16)!,
      ]),
    );
    final frame = _card.deflate(16);
    c.drawRect(frame, _metal(frame, .7));
    _fadePattern(c, 100, 246, () {
      c.clipRect(frame);
      for (final top in [frame.topLeft, frame.topRight]) {
        for (final r in [58.0, 96.0, 130.0]) {
          c.drawPath(
            _rosette(top, 32, r, r / 7),
            _stroke(const Color(0x45E3A468), .7),
          );
        }
      }
    });
    final arch = _arch(0);
    final box = arch.getBounds();
    _shadow(c, arch, 0, 18, const Color(0x55E3A468));
    c.save();
    c.clipPath(arch);
    c.drawRect(box, _vertical(box, sky));
    _halo(c, const Offset(180, 223), 144);
    if (this == ramadan || this == newYear) {
      final random = math.Random(19);
      for (var i = 0; i < 42; i++) {
        c.drawCircle(
          Offset(
            54 + random.nextDouble() * 250,
            44 + random.nextDouble() * 125,
          ),
          .35 + random.nextDouble() * .65,
          _fill(const Color(0x99FFF3D6)),
        );
      }
    }
    switch (this) {
      case ramadan:
        _crescent(c, const Offset(199, 112), 35);
        _spark(c, const Offset(225, 100), 7);
        _lantern(c, 88, 145, .49);
        _lantern(c, 126, 114, .34);
        _lantern(c, 270, 134, .45);
        _mosque(c, base, false);
      case adha:
        _sun(c, const Offset(180, 184), 38);
        _mosque(c, base, true);
      case hajj:
      case newYear:
        if (this == hajj) {
          _sun(c, const Offset(213, 151), 30);
          _minaret(c, 114, 209, .61, base.withValues(alpha: .72));
          _minaret(c, 143, 213, .46, base.withValues(alpha: .72));
        } else {
          _crescent(c, const Offset(183, 113), 41, thin: true);
          _spark(c, const Offset(218, 108), 5);
        }
        for (var i = 0; i < 3; i++) {
          final y = 186.0 + i * 16;
          final ridge = Path()
            ..moveTo(20, y)
            ..cubicTo(112, y - 35, 186, y + 47, 345, y - 13)
            ..lineTo(345, 250)
            ..lineTo(20, 250)
            ..close();
          c.save();
          if (i.isOdd) {
            c.translate(360, 0);
            c.scale(-1, 1);
          }
          c.drawPath(ridge, _fill(base.withValues(alpha: [.44, .74, 1.0][i])));
          c.drawPath(ridge, _stroke(const Color(0x88FFD491), .65));
          c.restore();
        }
    }
    _halo(c, const Offset(180, 240), 60);
    _shadow(c, arch, 2, 4, const Color(0x99000000), 6);
    c.restore();
    final rim = _arch(5);
    _shadow(c, arch, 2, 1.5, const Color(0x99000000), 3);
    c.drawPath(arch, _metal(box, 2.2));
    c.drawPath(
      arch.shift(const Offset(0, -.9)),
      _stroke(const Color(0x66FFFFFF), .7),
    );
    c.drawPath(rim, _metal(box, .8));
    if (this != hajj) {
      final metric = _arch(9).computeMetrics().first;
      final arc = metric
          .extractPath(109, metric.length - 238 - 109)
          .computeMetrics()
          .first;
      final scallops = Path()..moveTo(61, 124);
      for (var i = 1; i <= 11; i++) {
        scallops.arcToPoint(
          arc.getTangentForOffset(arc.length * i / 11)!.position,
          radius: const Radius.circular(21),
          clockwise: false,
        );
      }
      c.drawPath(
        scallops,
        _stroke(_light.withValues(alpha: this == adha ? .8 : .4), .9),
      );
    }
    if (rule) _divider(c, 247, 80);
  }
}

void _sun(Canvas c, Offset at, double radius) {
  _halo(c, at, radius * 3);
  c.drawCircle(
    at,
    radius,
    _vertical(Rect.fromCircle(center: at, radius: radius), const [
      Color(0xFFFFF6D1),
      Color(0xFFFBC572),
    ]),
  );
}

void _minaret(Canvas c, double x, double y, double scale, Color color) {
  c.save();
  c.translate(x, y);
  c.scale(scale);
  final shape = Path()
    ..moveTo(-6, 0)
    ..lineTo(-4, -91)
    ..lineTo(0, -118)
    ..lineTo(4, -91)
    ..lineTo(6, 0)
    ..close();
  for (final h in [-89.0, -65.0]) {
    shape.addRect(Rect.fromLTRB(-8, h, 8, h + 4));
    c.drawLine(Offset(-8, h - 1), Offset(8, h - 1), _stroke(_light, 1));
  }
  c.drawPath(shape, _fill(color));
  c.drawCircle(const Offset(0, -117), 1.8, _fill(_light));
  c.restore();
}

void _mosque(Canvas c, Color base, bool arcade) {
  for (final x in [106.0, 254.0]) {
    _minaret(c, x, arcade ? 201 : 219, arcade ? .86 : .45, base);
  }
  final hall = Path()..addRect(Rect.fromLTRB(42, arcade ? 201 : 219, 318, 245));
  if (arcade) {
    hall.fillType = PathFillType.evenOdd;
    for (var x = 60.0; x <= 300; x += 30) {
      hall
        ..moveTo(x - 11, 233)
        ..lineTo(x - 11, 219)
        ..quadraticBezierTo(x - 11, 210, x, 206)
        ..quadraticBezierTo(x + 11, 210, x + 11, 219)
        ..lineTo(x + 11, 233)
        ..close();
    }
  } else {
    for (final (x, r) in [(126.0, 15.0), (180.0, 36.0), (234.0, 15.0)]) {
      final apex = 219 - r * 1.28;
      hall
        ..moveTo(x - r, 219)
        ..cubicTo(x - r * 1.2, 219 - r * .8, x - 5, apex + 10, x, apex)
        ..cubicTo(x + 5, apex + 10, x + r * 1.2, 219 - r * .8, x + r, 219)
        ..close();
      c.drawLine(Offset(x, apex), Offset(x, apex - 8), _stroke(_light, .9));
      c.drawCircle(Offset(x, apex - 5), 1.8, _fill(_light));
    }
  }
  c.drawPath(hall, _fill(base));
  c.drawPath(hall, _stroke(const Color(0x88FFDB99), .8));
}

/// The lantern is drawn around the centre of its pierced glass chamber.
void _lantern(Canvas c, double x, double y, double scale) {
  c.save();
  c.translate(x, y);
  c.scale(scale);
  const bounds = Rect.fromLTRB(-26, -56, 26, 48);
  final line = _metal(bounds, 2);
  _halo(c, Offset.zero, 105);
  c.drawLine(const Offset(0, -300), const Offset(0, -56), line);
  c.drawCircle(const Offset(0, -52), 5, line);
  final body = Path()
    ..moveTo(-24, -24)
    ..lineTo(24, -24)
    ..lineTo(19, 27)
    ..lineTo(-19, 27)
    ..close();
  c.drawPath(
    body,
    Paint()
      ..shader = ui.Gradient.radial(
        Offset.zero,
        33,
        const [Colors.white, _light, _amber, _clay],
        const [0, .4, .8, 1],
      ),
  );
  c.drawPath(body, line);
  final cap = Path()
    ..moveTo(-27, -25)
    ..quadraticBezierTo(-18, -42, 0, -48)
    ..quadraticBezierTo(18, -42, 27, -25)
    ..close()
    ..moveTo(-23, 28)
    ..lineTo(23, 28)
    ..lineTo(14, 36)
    ..lineTo(-14, 36)
    ..close();
  c.drawPath(cap, _metal(bounds));
  for (final side in [-1.0, 1.0]) {
    c.drawLine(Offset(side * 14, -24), Offset(side * 10, 27), line);
    c.drawLine(Offset(side * 14, -24), Offset(0, -9), line);
    c.drawLine(Offset(side * 10, 27), Offset(0, 12), line);
  }
  c.drawPath(_star(Offset.zero, 9, inset: .51), _metal(bounds, 1));
  c.drawPath(
    _star(const Offset(0, 43), 7, points: 4, inset: .5),
    _metal(bounds),
  );
  c.restore();
}

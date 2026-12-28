part of 'card_art.dart';

enum GoldFoil implements CardArt {
  adha(Color(0xFF121820), Color(0xFF1C2736)),
  hajj(Color(0xFF11100E), Color(0xFF30281B)),
  wedding(_navy, Color(0xFF1B3159)),
  success(Color(0xFF0D1626), Color(0xFF1D355E));

  const GoldFoil(this.velvet, this.bloom);
  final Color velvet, bloom;
  @override
  CardLayout get layout => CardLayout.foil;
  @override
  Color get ink => _cream;

  @override
  void paint(Canvas c, {bool rule = true}) {
    c.drawRect(
      _card,
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(180, 165),
          288,
          [bloom, velvet, Color.lerp(velvet, Colors.black, .25)!],
          const [0, .68, 1],
        ),
    );
    for (final inset in [18.0, 24.0]) {
      final rect = _card.deflate(inset);
      final corners = Path();
      for (final point in [
        rect.topLeft,
        rect.topRight,
        rect.bottomLeft,
        rect.bottomRight,
      ]) {
        corners.addPath(_circle(point, 10), Offset.zero);
      }
      final frame = Path.combine(
        PathOperation.difference,
        Path()..addRect(rect),
        corners,
      );
      _engrave(c, frame, inset == 18 ? 1 : .55, bounds: rect);
    }
    c.save();
    c.translate(180, 118);
    _halo(c, Offset.zero, 85, color: _clay);
    _engrave(c, _circle(Offset.zero, 48), .9);
    _engrave(c, _circle(Offset.zero, 40), .55);
    if (this == wedding) {
      _engrave(c, _rosette(Offset.zero, 12, 53, 14, hole: 29), 1.25);
    } else {
      final ticks = Path();
      for (var i = 0; i < 72; i++) {
        final angle = _turn * i / 72;
        final start = Offset.fromDirection(angle, 42);
        final end = Offset.fromDirection(angle, i % 3 == 0 ? 47 : 44);
        ticks
          ..moveTo(start.dx, start.dy)
          ..lineTo(end.dx, end.dy);
      }
      _engrave(c, ticks, .75);
    }
    switch (this) {
      case adha:
        for (final r in [35.0, 30.0, 20.0]) {
          _engrave(c, _star(Offset.zero, r), r == 30 ? 2 : .9);
        }
        c.drawCircle(const Offset(0, -29), 9, _fill(velvet));
        _crescent(c, const Offset(0, -29), 7);
        _engrave(c, _rosette(Offset.zero, 8, 19, 6), 1);
      case hajj:
        _kaaba(c);
      case wedding:
        _rings(c);
      case success:
        _laurels(c);
        _halo(c, const Offset(0, -5), 38);
        final star = _star(const Offset(0, -5), 23, inset: .34);
        _engrave(c, star, 1.35);
        c.drawPath(
          _star(const Offset(0, -5), 13, inset: .34),
          _metal(star.getBounds()),
        );
    }
    c.restore();
    if (rule) _divider(c, 290, 84, triple: true);
  }

  void _rings(Canvas c) {
    final left = _circle(const Offset(-8, 0), 14);
    final right = _circle(const Offset(8, 0), 14);
    void ring(Path path) {
      c.drawPath(path, _stroke(bloom, 6));
      _engrave(c, path, 3);
      _engrave(c, path, .55);
    }

    ring(left);
    ring(right);
    c.save();
    c.clipRect(const Rect.fromLTRB(-6, 6, 6, 18));
    ring(left);
    c.restore();
  }
}

void _engrave(
  Canvas c,
  Path path,
  double width, {
  Rect bounds = const Rect.fromLTRB(-48, -48, 48, 48),
}) {
  _shadow(c, path, 1.5, 1.5, const Color(0x73000000), width + .5);
  c.drawPath(path, _metal(bounds, width));
  if (width >= 1) {
    c.drawPath(
      path.shift(const Offset(0, -.45)),
      _stroke(const Color(0x50FFFFFF), .5),
    );
  }
}

void _kaaba(Canvas c) {
  const bounds = Rect.fromLTRB(-26, -28, 26, 28);
  final roof = Path()
    ..moveTo(-25, -17)
    ..lineTo(0, -27)
    ..lineTo(25, -17)
    ..lineTo(0, -7)
    ..close();
  c.drawPath(roof, _fill(const Color(0xFF514333)));
  _engrave(c, roof, 1);
  for (final side in [1.0, -1.0]) {
    c.save();
    c.scale(side, 1);
    final wall = Path()
      ..moveTo(0, -7)
      ..lineTo(25, -17)
      ..lineTo(25, 17)
      ..lineTo(0, 27)
      ..close();
    c.drawPath(
      wall,
      _fill(side > 0 ? const Color(0xFF110F0A) : const Color(0xFF352B20)),
    );
    _engrave(c, wall, 1);
    final band = Path()
      ..moveTo(0, 0)
      ..lineTo(25, -10)
      ..moveTo(0, 4)
      ..lineTo(25, -6);
    _engrave(c, band, 1.7);
    for (var i = 1; i <= 4; i++) {
      c.drawCircle(Offset(i * 5, 8 - i * 2), .95, _metal(bounds));
    }
    if (side > 0) {
      final door = Path()
        ..moveTo(14, 6)
        ..lineTo(20, 3.6)
        ..relativeLineTo(0, 11)
        ..relativeLineTo(-6, 2.4)
        ..close();
      c.drawPath(door, _metal(bounds));
    }
    c.restore();
  }
}

void _laurels(Canvas c) {
  for (final side in [1.0, -1.0]) {
    c.save();
    c.scale(side, 1);
    final stem = Path()
      ..moveTo(-6, 33)
      ..cubicTo(30, 27, 33, 0, 29, -17);
    final metric = stem.computeMetrics().first;
    _engrave(c, stem, .9);
    for (var i = 0; i < 7; i++) {
      final tangent = metric.getTangentForOffset(15 + i * 8)!;
      c.save();
      c.translate(tangent.position.dx, tangent.position.dy);
      c.rotate(-tangent.angle + math.pi / 2);
      for (final angle in [-.62, .62]) {
        c.save();
        c.rotate(angle);
        final leaf = _leaf(3.7, 10);
        c.drawPath(leaf, _metal(leaf.getBounds()));
        c.restore();
      }
      c.restore();
    }
    c.restore();
  }
}

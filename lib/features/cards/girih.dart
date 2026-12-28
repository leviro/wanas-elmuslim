part of 'card_art.dart';

enum Girih implements CardArt {
  fitr(_navy),
  umrah(Color(0xFF14332C)),
  wedding(Color(0xFF4A1F2D));

  const Girih(this.field);
  final Color field;
  @override
  Color get ink => _navy;
  @override
  CardLayout get layout => CardLayout.girih;

  @override
  void paint(Canvas c, {bool rule = true}) {
    c.drawRect(_card, _fill(field));
    final page = _cartouche(34);
    c.save();
    c.clipPath(
      Path.combine(PathOperation.difference, Path()..addRect(_card), page),
    );
    // Cross the copper and gold bands in opposite orders on adjacent tiles.
    final copper = Path();
    final gold = Path();
    final over = Path();
    for (var row = 0; row < 10; row++) {
      for (var col = 0; col < 8; col++) {
        if (row > 0 && row < 9 && col > 0 && col < 7) continue;
        final at = Offset(22.5 + col * 45, 22.5 + row * 45);
        final band = _star(at, 28, inset: .66);
        copper.addPath(band, Offset.zero);
        if ((row + col).isEven) over.addPath(band, Offset.zero);
        gold.addPath(_star(at, 15, inset: .56), Offset.zero);
        gold.addPath(_star(at, 22.5), Offset.zero);
      }
    }
    final ribbon = _stroke(
      this == wedding ? const Color(0xFFCC8191) : _clay,
      1.5,
    );
    final gap = _stroke(field, 3.4);
    c.drawPath(copper, ribbon);
    c.drawPath(gold, gap);
    c.drawPath(gold, _metal(_card, 1.4));
    c.drawPath(over, gap);
    c.drawPath(over, ribbon);
    c.drawRect(_card.deflate(5), _metal(_card, .8));
    c.restore();

    c.save();
    c.clipPath(page);
    c.drawRect(
      _card,
      _fill(this == wedding ? const Color(0xFFF7F1E8) : _cream),
    );
    _shadow(c, page, 3, 6, const Color(0x61000000), 7);
    c.restore();
    c.drawPath(page, _metal(_card, 1.6));
    c.drawPath(_cartouche(38), _stroke(_clay, .65));
    _crown(c);
    if (rule) _divider(c, 254, 62);
    for (final sign in [-1.0, 1.0]) {
      c.save();
      c.translate(180 + sign * 8, 254);
      c.rotate(sign * 1.28);
      final leaf = _leaf(5, 20);
      c.drawPath(leaf, _metal(leaf.getBounds()));
      c.restore();
    }
  }

  void _crown(Canvas c) {
    c.save();
    c.translate(180, 96);
    const box = Rect.fromLTRB(-38, -38, 38, 38);
    _halo(c, Offset.zero, 75, light: true);
    final rays = Path();
    for (var i = 0; i < 32; i++) {
      final angle = i * _turn / 32;
      final a = Offset.fromDirection(angle, 31);
      final b = Offset.fromDirection(angle, i.isEven ? 40 : 35);
      rays
        ..moveTo(a.dx, a.dy)
        ..lineTo(b.dx, b.dy);
    }
    c.drawPath(rays, _stroke(_clay, .6));
    final motif = _rosette(Offset.zero, 16, 36, 8, hole: 11);
    _shadow(c, motif, 1, 1.5, const Color(0x44000000));
    c.drawPath(motif, _metal(box));
    c.drawPath(motif, _stroke(_clay, .55));
    c.drawCircle(Offset.zero, 26, _fill(field));
    c.drawCircle(Offset.zero, 24, _metal(box, .9));
    final engraving = _metal(box, 1.25);
    switch (this) {
      case fitr:
        c.drawPath(_rosette(Offset.zero, 16, 23, 4.5), engraving);
        c.drawPath(_star(Offset.zero, 12, inset: .6), _metal(box));
        c.drawCircle(Offset.zero, 5, _fill(field));
      case umrah:
        final dome = Path()
          ..moveTo(0, -20)
          ..lineTo(0, -13)
          ..moveTo(-15, 6)
          ..lineTo(15, 6)
          ..moveTo(-14, 10)
          ..lineTo(14, 10);
        for (var i = -2; i <= 2; i++) {
          dome
            ..moveTo(i * 6, 6)
            ..cubicTo(i * 7.5, -6, i * 2, -7, 0, -14);
        }
        for (var i = -2; i <= 2; i++) {
          dome
            ..moveTo(i * 5, 10)
            ..relativeLineTo(0, 5);
        }
        c.drawPath(dome, engraving);
      case wedding:
        for (final sign in [-1.0, 1.0]) {
          c.save();
          c.scale(sign, 1);
          final vine = Path()
            ..moveTo(0, 18)
            ..cubicTo(0, 6, 19, 9, 16, -6)
            ..cubicTo(14, -15, 4, -8, 9, -3)
            ..quadraticBezierTo(14, 0, 13, -5);
          c.drawPath(vine, engraving);
          c.restore();
        }
        c.drawPath(_leaf(7, 21).shift(const Offset(0, 4)), _metal(box));
    }
    c.restore();
  }
}

Path _cartouche(double inset) {
  final rect = _card.deflate(inset);
  final path = Path()..moveTo(rect.left + 30, rect.top);
  for (final (corner, dx, dy) in [
    (rect.topRight, 1.0, 0.0),
    (rect.bottomRight, 0.0, 1.0),
    (rect.bottomLeft, -1.0, 0.0),
    (rect.topLeft, 0.0, -1.0),
  ]) {
    Offset point(double before, double after) =>
        corner.translate(-dx * before - dy * after, -dy * before + dx * after);
    final a = point(30, 0);
    path
      ..lineTo(a.dx, a.dy)
      ..arcToPoint(point(20, 10), radius: const Radius.circular(10))
      ..arcToPoint(
        point(10, 20),
        radius: const Radius.circular(10),
        clockwise: false,
      )
      ..arcToPoint(point(0, 30), radius: const Radius.circular(10));
  }
  return path..close();
}

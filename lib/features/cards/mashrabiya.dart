part of 'card_art.dart';

enum Mashrabiya implements CardArt {
  ramadan(_cream, Color(0xFFEADBC4), _clay),
  friday(_cream, Color(0xFFEDE2CE), Color(0xFFC7935B)),
  recovery(Color(0xFFF4F6F1), Color(0xFFDCE5D8), Color(0xFF5F7F67));

  const Mashrabiya(this.wall, this.shade, this.wood);
  final Color wall, shade, wood;

  @override
  Color get ink => _navy;
  @override
  CardLayout get layout => CardLayout.lattice;

  Path _screen() {
    final slab = switch (this) {
      ramadan =>
        Path()
          ..moveTo(160, -10)
          ..lineTo(370, -10)
          ..lineTo(370, 203)
          ..quadraticBezierTo(160, 185, 160, -10)
          ..close(),
      friday => _star(const Offset(324, 30), 175, points: 4, inset: 1),
      recovery => _circle(const Offset(360, 0), 200),
    };
    final holes = Path();
    final hex = this == ramadan;
    final pitch = hex ? 36.0 : 44.0;
    for (var row = 0; row <= 7; row++) {
      for (var col = 0; col <= 5; col++) {
        final at = Offset(
          162 + col * pitch + (hex && row.isOdd ? 18 : 0),
          row * (hex ? 31 : 44) + 7,
        );
        holes.addPath(
          _star(at, pitch * .48, points: hex ? 6 : 8, inset: .63),
          Offset.zero,
        );
        if (!hex) {
          holes.addPath(
            _star(at.translate(22, 22), 13, points: 4, inset: .48),
            Offset.zero,
          );
        }
      }
    }
    return Path.combine(PathOperation.difference, slab, holes);
  }

  @override
  void paint(Canvas c, {bool rule = true}) {
    c.drawRect(_card, _vertical(_card, [shade, wall, wall]));
    _halo(c, const Offset(213, 68), 210, color: const Color(0xFFFFDB8C));
    final panel = _screen();
    _fadePattern(c, 130, 211, () {
      final skew = Matrix4.identity()..setEntry(0, 1, -.35);
      final cast = panel.transform(skew.storage).shift(const Offset(-50, 43));
      _shadow(c, cast, 0, 5, const Color(0x462A1F14));
      for (var i = 0; i < 3; i++) {
        final x = 178.0 + i * 69;
        final ray = Path()
          ..moveTo(x, 0)
          ..relativeLineTo(37, 0)
          ..lineTo(x - 100, 212)
          ..relativeLineTo(-101, 0)
          ..close();
        c.drawPath(
          ray,
          Paint()
            ..shader = ui.Gradient.linear(
              Offset(x, 0),
              Offset(x - 140, 212),
              const [Color(0x40FFF4D6), Color(0x00FFF4D6)],
            ),
        );
      }
      _shadow(c, panel, 2, 2, const Color(0x602A1F14));
      c.drawPath(
        panel,
        _vertical(panel.getBounds(), [
          Color.lerp(wood, Colors.black, .26)!,
          wood,
          Color.lerp(wood, _light, .32)!,
        ]),
      );
      c.drawPath(panel, _stroke(const Color(0x85FFF4D6), .95));
    });
    switch (this) {
      case ramadan:
        _crescent(c, const Offset(94, 112), 45, thin: true, light: true);
        _spark(c, const Offset(121, 95), 8, light: true);
      case friday:
        _halo(c, const Offset(148, 104), 108);
        _spark(c, const Offset(145, 101), 14, light: true);
        _spark(c, const Offset(102, 136), 5, light: true);
      case recovery:
        _branch(c);
    }
    if (rule) {
      const bar = Rect.fromLTRB(248, 306, 324, 307.5);
      c.drawRect(bar, _metal(bar));
    }
  }

  void _branch(Canvas c) {
    final stem = Path()
      ..moveTo(54, 194)
      ..cubicTo(113, 146, 82, 113, 148, 57);
    final metric = stem.computeMetrics().first;
    _shadow(c, stem, 3, 2, const Color(0x332A1F14), 2);
    c.drawPath(stem, _stroke(wood, 1.6));
    for (var i = 1; i <= 9; i++) {
      final t = metric.getTangentForOffset(i * 16)!;
      c.save();
      c.translate(t.position.dx, t.position.dy);
      c.rotate(-t.angle + math.pi / 2 + (i.isEven ? .9 : -.85));
      final leaf = _leaf(9, 42 - i * 1.5);
      _shadow(c, leaf, 2, 2, const Color(0x222A1F14));
      c.drawPath(
        leaf,
        _vertical(leaf.getBounds(), [wood, const Color(0xFFB6C398)]),
      );
      c.drawLine(Offset.zero, const Offset(0, -22), _stroke(_cream, .6));
      c.restore();
    }
  }
}

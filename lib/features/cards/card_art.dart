/// All dimensions are in the shared 360 × 450 print coordinate system.
library;

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

part 'mihrab.dart';
part 'paper_cut.dart';
part 'girih.dart';
part 'mashrabiya.dart';
part 'gold_foil.dart';
part 'editorial.dart';

const _card = Rect.fromLTWH(0, 0, 360, 450);
const _navy = BrandPalette.navy;
const _cream = BrandPalette.cream;
const _amber = BrandPalette.amber;
const _clay = BrandPalette.terracotta;
const _light = Color(0xFFFFE7B7);
const _turn = 2 * math.pi;

abstract interface class CardArt {
  CardLayout get layout;
  Color get ink;

  /// [rule] draws the line that parts the title from the wish.
  void paint(Canvas canvas, {bool rule = true});
}

/// Vertical positions are centres for names/signature, the alphabetic
/// baseline for Amiri, and the top of the (up to two line) wish.
enum CardLayout {
  mihrab(
    to: 268,
    baseline: 318,
    size: 38,
    wish: 347,
    width: 292,
    from: 396,
    mark: 418,
  ),
  paper(
    to: 235,
    baseline: 292,
    size: 40,
    wish: 332,
    width: 288,
    from: 387,
    mark: 418,
  ),
  girih(
    to: 156,
    baseline: 224,
    size: 44,
    wish: 269,
    width: 244,
    from: 346,
    mark: 396,
  ),
  lattice(
    to: 219,
    baseline: 282,
    size: 42,
    wish: 315,
    width: 280,
    from: 380,
    mark: 418,
    right: 324,
  ),
  foil(
    to: 194,
    baseline: 258,
    size: 46,
    wish: 305,
    width: 272,
    from: 368,
    mark: 406,
  ),
  poster(
    to: 218,
    baseline: 282,
    size: 46,
    wish: 312,
    width: 276,
    from: 398,
    mark: 398,
    right: 328,
  );

  const CardLayout({
    required this.to,
    required this.baseline,
    required this.size,
    required this.wish,
    required this.width,
    required this.from,
    required this.mark,
    this.right,
  });
  final double to, baseline, size, wish, width, from, mark;
  final double? right;
}

class CardPainter extends CustomPainter {
  const CardPainter(this.art, this.title, {this.rule = true});

  final CardArt art;
  final String title;
  final bool rule;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / _card.width, size.height / _card.height);
    canvas.clipRect(_card);
    art.paint(canvas, rule: rule);
    canvas.drawRect(
      _card,
      Paint()
        ..shader = ui.Gradient.radial(
          _card.center,
          290,
          const [Colors.transparent, Color(0x1F000000)],
          const [.46, 1],
        ),
    );
    canvas.drawPicture(_grain);
    _title(canvas);
    canvas.restore();
  }

  void _title(Canvas canvas) {
    final layout = art.layout;
    final foil = layout == CardLayout.foil;

    final text = TextPainter(
      textDirection: TextDirection.rtl,
      text: TextSpan(
        text: title,
        style: TextStyle(
          fontFamily: kQuranFont,
          fontSize: layout.size,
          height: 1.5,
          color: art.ink,
          shadows: foil
              ? const [
                  Shadow(
                    color: Color(0x99000000),
                    offset: Offset(0, 1.5),
                    blurRadius: 2,
                  ),
                ]
              : null,
        ),
      ),
    )..layout();
    final scale = math.min(1.0, layout.width / text.width);
    final x = layout.right == null
        ? (360 - text.width * scale) / 2
        : layout.right! - text.width * scale;
    final baseline = text.computeDistanceToActualBaseline(
      TextBaseline.alphabetic,
    );
    canvas.translate(x, layout.baseline);
    canvas.scale(scale);
    canvas.translate(0, -baseline);
    if (foil) {
      final metallic = _metal(Offset.zero & text.size);
      // TextPainter snapshots the paint when laying out the paragraph.
      text.text = TextSpan(
        text: title,
        style: text.text!.style!.copyWith(foreground: metallic),
      );
      text.layout();
    }
    text.paint(canvas, Offset.zero);
    text.dispose();
  }

  @override
  bool shouldRepaint(CardPainter old) =>
      old.art != art || old.title != title || old.rule != rule;
}

// Record the texture once for all thumbnails and full-resolution exports.
final ui.Picture _grain = () {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  final random = math.Random(71);
  for (final color in [Colors.white, Colors.black]) {
    canvas.drawPoints(ui.PointMode.points, [
      for (var i = 0; i < 1100; i++)
        Offset(random.nextDouble() * 360, random.nextDouble() * 450),
    ], _stroke(color.withValues(alpha: .025), .6));
  }
  return recorder.endRecording();
}();

Paint _fill(Color color) => Paint()..color = color;
Paint _stroke(Color color, double width) => _fill(color)
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..strokeCap = StrokeCap.round
  ..strokeJoin = StrokeJoin.round;

Paint _vertical(Rect rect, List<Color> colors) =>
    Paint()
      ..shader = ui.Gradient.linear(
        rect.topCenter,
        rect.bottomCenter,
        colors,
        List.generate(colors.length, (i) => i / (colors.length - 1)),
      );

ui.Shader _gold(Rect rect) {
  final axis = Offset.fromDirection(32 * math.pi / 180);
  final half = axis * ((rect.width * axis.dx + rect.height * axis.dy) / 2);
  return ui.Gradient.linear(
    rect.center - half,
    rect.center + half,
    const [
      Color(0xFF9A6127),
      _amber,
      Color(0xFFFCE4B8),
      Color(0xFFD6934C),
      Color(0xFF8E5621),
    ],
    const [0, .25, .5, .75, 1],
  );
}

Paint _metal(Rect rect, [double? width]) =>
    (width == null ? Paint() : _stroke(Colors.white, width))
      ..shader = _gold(rect);

void _shadow(
  Canvas c,
  Path path,
  double dy,
  double blur,
  Color color, [
  double? width,
]) {
  final paint = width == null ? _fill(color) : _stroke(color, width);
  paint.maskFilter = MaskFilter.blur(BlurStyle.normal, blur);
  c.drawPath(path.shift(Offset(0, dy)), paint);
}

void _halo(
  Canvas c,
  Offset at,
  double radius, {
  bool light = false,
  Color color = _light,
}) {
  // Fainter on light paper. Plain layering: screen and soft light read the
  // canvas back and drag on a phone, and with light colours they look much
  // the same.
  final strength = light ? .6 : 1.0;
  c.drawCircle(
    at,
    radius,
    Paint()
      ..shader = ui.Gradient.radial(
        at,
        radius,
        [
          color.withValues(alpha: .32 * strength),
          color.withValues(alpha: .09 * strength),
          color.withValues(alpha: 0),
        ],
        const [0, .48, 1],
      ),
  );
}

void _fadePattern(Canvas c, double start, double end, void Function() draw) {
  final area = Rect.fromLTRB(0, 0, 360, end);
  c.saveLayer(area, Paint());
  c.clipRect(area);
  draw();
  c.drawRect(
    area,
    Paint()
      ..blendMode = BlendMode.dstIn
      ..shader = ui.Gradient.linear(Offset(0, start), Offset(0, end), const [
        Colors.white,
        Colors.transparent,
      ]),
  );
  c.restore();
}

Path _star(Offset at, double radius, {int points = 8, double inset = .765}) =>
    Path()..addPolygon([
      for (var i = 0; i < points * 2; i++)
        at +
            Offset.fromDirection(
              math.pi * (i / points - .5),
              radius * (i.isEven ? 1 : inset),
            ),
    ], true);

Path _circle(Offset at, double radius) =>
    Path()..addOval(Rect.fromCircle(center: at, radius: radius));

void _crescent(
  Canvas c,
  Offset at,
  double r, {
  bool thin = false,
  bool light = false,
}) {
  _halo(c, at, 3 * r, light: light);
  final moon = Path.combine(
    PathOperation.difference,
    _circle(at, r),
    _circle(at.translate(r * (thin ? .18 : .34), -r * .17), r * .97),
  );
  final bounds = moon.getBounds();
  _shadow(c, moon, 1, 1, const Color(0x30000000));
  c.drawPath(
    moon,
    light
        ? _metal(bounds)
        : _vertical(bounds, const [Colors.white, _light, _amber]),
  );
  c.drawPath(moon, _stroke(const Color(0x88FFFFFF), .5));
}

void _spark(Canvas c, Offset at, double r, {bool light = false}) {
  _halo(c, at, 3 * r, light: light);
  final star = _star(at, r, points: 4, inset: .23);
  c.drawPath(star, light ? _metal(star.getBounds()) : _fill(_light));
}

void _divider(Canvas c, double y, double half, {bool triple = false}) {
  final bar = Path()
    ..addPolygon([
      Offset(180 - half, y),
      Offset(171, y - .65),
      Offset(171, y + .65),
    ], true);
  final right = Path()
    ..addPolygon([
      Offset(180 + half, y),
      Offset(189, y - .65),
      Offset(189, y + .65),
    ], true);
  final path = bar..addPath(right, Offset.zero);
  for (final x in triple ? [174.0, 180.0, 186.0] : [180.0]) {
    path.addPath(
      _star(Offset(x, y), x == 180 ? 3.6 : 1.7, points: 4, inset: .707),
      Offset.zero,
    );
  }
  _shadow(c, path, 1, 1, const Color(0x44000000));
  c.drawPath(path, _metal(path.getBounds()));
}

/// An almond-shaped leaf, also used for radial ornaments.
Path _leaf(double width, double length) => Path()
  ..moveTo(0, 0)
  ..cubicTo(-width, -length * .4, -width * .5, -length * .76, 0, -length)
  ..cubicTo(width * .5, -length * .76, width, -length * .4, 0, 0)
  ..close();

Path _rosette(
  Offset at,
  int count,
  double radius,
  double width, {
  double hole = 0,
}) {
  final path = Path();
  final petal = _leaf(width, radius - hole);
  for (var i = 0; i < count; i++) {
    final matrix = Matrix4.identity()..rotateZ(i * _turn / count);
    path.addPath(petal.shift(Offset(0, -hole)), at, matrix4: matrix.storage);
  }
  return path;
}

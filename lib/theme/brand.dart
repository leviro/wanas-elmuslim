/// The logo, drawn from the same paths as the launcher icon so it can take the
/// theme's colours and any size.
library;

import 'package:material_ui/material_ui.dart';

import 'brand_paths.dart';

Path _parse(String data) {
  final path = Path()..fillType = PathFillType.evenOdd;
  for (final match in RegExp('([MCZ])([^MCZ]*)').allMatches(data)) {
    final n = [
      for (final v in match[2]!.trim().split(' '))
        if (v.isNotEmpty) double.parse(v),
    ];
    switch (match[1]) {
      case 'M':
        path.moveTo(n[0], n[1]);
      case 'C':
        for (var i = 0; i < n.length; i += 6) {
          path.cubicTo(n[i], n[i + 1], n[i + 2], n[i + 3], n[i + 4], n[i + 5]);
        }
      case 'Z':
        path.close();
    }
  }
  return path;
}

final Path _mark = _parse(kMarkPath);
final Path _drop = _parse(kDropPath);
final Path _word = _parse(kWordPath);

/// The lamp and open book.
class BrandMark extends StatelessWidget {
  const BrandMark({
    super.key,
    required this.size,
    required this.color,
    required this.flame,
  });

  final double size;
  final Color color;
  final Color flame;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ونس المسلم',
    image: true,
    child: CustomPaint(
      size: Size.square(size),
      painter: _LogoPainter(kMarkBounds, [(_mark, color), (_drop, flame)]),
    ),
  );
}

/// The lettered name, «ونس المسلم».
class BrandWordmark extends StatelessWidget {
  const BrandWordmark({super.key, required this.height, required this.color});

  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'ونس المسلم',
    image: true,
    child: CustomPaint(
      size: Size(height * kWordBounds.width / kWordBounds.height, height),
      painter: _LogoPainter(kWordBounds, [(_word, color)]),
    ),
  );
}

class _LogoPainter extends CustomPainter {
  const _LogoPainter(this.bounds, this.layers);

  final Rect bounds;
  final List<(Path, Color)> layers;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = (size.width / bounds.width) < (size.height / bounds.height)
        ? size.width / bounds.width
        : size.height / bounds.height;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-bounds.center.dx, -bounds.center.dy);
    for (final (path, color) in layers) {
      canvas.drawPath(path, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_LogoPainter old) =>
      old.layers.length != layers.length ||
      [for (var i = 0; i < layers.length; i++) layers[i].$2].toString() !=
          [for (final layer in old.layers) layer.$2].toString();
}

/// Floating action bar anchored to the selected ayah.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import 'mushaf_text.dart';

/// One icon action in [AyahToolbar].
class AyahToolbarAction {
  const AyahToolbarAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.active = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool active;
}

/// Computed screen placement of [AyahToolbar] inside the reader stage.
class AyahToolbarPlacement {
  const AyahToolbarPlacement({
    required this.left,
    required this.top,
    required this.width,
    required this.height,
    required this.pointerX,
    required this.pointingDown,
  });

  final double left;
  final double top;
  final double width;
  final double height;

  /// Horizontal centre of the triangular pointer relative to [left].
  final double pointerX;

  /// True when the toolbar sits above the ayah and points down to it.
  final bool pointingDown;
}

const double _buttonSize = 48;
const double _horizontalPad = 6;
const double _pillHeight = 52;
const double _pointerHeight = 7;
const double _pointerWidth = 14;
const double _gap = 6;
const double _edgeMargin = 8;

/// Places a toolbar of [actionCount] icons above [anchor.firstLine], or below
/// [anchor.lastLine] when there is no room above, always fully inside [bounds].
AyahToolbarPlacement computeToolbarPlacement({
  required AyahAnchor anchor,
  required Size bounds,
  required int actionCount,
}) {
  final totalHeight = _pillHeight + _pointerHeight;
  final maxWidth = math.max(0.0, bounds.width - 2 * _edgeMargin);
  final naturalWidth = actionCount * _buttonSize + 2 * _horizontalPad;
  final width = math.min(naturalWidth, maxWidth);

  final aboveTop = anchor.firstLine.top - totalHeight - _gap;
  final belowTop = anchor.lastLine.bottom + _gap;
  final maxTop = math.max(
    _edgeMargin,
    bounds.height - totalHeight - _edgeMargin,
  );

  final bool pointingDown;
  final double top;
  if (aboveTop >= _edgeMargin) {
    pointingDown = true;
    top = aboveTop;
  } else if (belowTop + totalHeight <= bounds.height - _edgeMargin) {
    pointingDown = false;
    top = belowTop;
  } else {
    // Very tall ayah leaving no clear margin above or below: stay on screen.
    final spaceAbove = anchor.firstLine.top;
    final spaceBelow = bounds.height - anchor.lastLine.bottom;
    pointingDown = spaceAbove >= spaceBelow;
    top = pointingDown ? _edgeMargin : maxTop;
  }

  final targetX = (pointingDown ? anchor.firstLine : anchor.lastLine).center.dx;
  final maxLeft = math.max(_edgeMargin, bounds.width - width - _edgeMargin);
  final left = (targetX - width / 2).clamp(_edgeMargin, maxLeft);

  final minPointerX = math.min(width / 2, AppRadii.card + _pointerWidth / 2);
  final maxPointerX = math.max(minPointerX, width - minPointerX);
  final pointerX = (targetX - left).clamp(minPointerX, maxPointerX);

  return AyahToolbarPlacement(
    left: left,
    top: top,
    width: width,
    height: totalHeight,
    pointerX: pointerX,
    pointingDown: pointingDown,
  );
}

class AyahToolbar extends StatelessWidget {
  const AyahToolbar({
    super.key,
    required this.anchor,
    required this.bounds,
    required this.actions,
  });

  final AyahAnchor anchor;
  final Size bounds;
  final List<AyahToolbarAction> actions;

  @override
  Widget build(BuildContext context) {
    if (actions.isEmpty || bounds.isEmpty) return const SizedBox.shrink();
    final placement = computeToolbarPlacement(
      anchor: anchor,
      bounds: bounds,
      actionCount: actions.length,
    );
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final fill = dark ? scheme.surfaceContainerHigh : BrandPalette.navy;
    final border = dark
        ? scheme.outline
        : BrandPalette.ink.withValues(alpha: 0.45);
    const foreground = BrandPalette.cream;
    const activeColor = BrandPalette.amber;

    final bubble = GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: SizedBox(
        width: placement.width,
        height: placement.height,
        child: CustomPaint(
          painter: _ToolbarBubblePainter(
            fill: fill,
            border: border,
            pointerX: placement.pointerX,
            pointingDown: placement.pointingDown,
            dark: dark,
          ),
          child: Padding(
            padding: EdgeInsets.only(
              top: placement.pointingDown ? 0 : _pointerHeight,
              bottom: placement.pointingDown ? _pointerHeight : 0,
            ),
            child: SizedBox(
              height: _pillHeight,
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics:
                    actions.length * _buttonSize + 2 * _horizontalPad >
                        placement.width
                    ? null
                    : const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.symmetric(horizontal: _horizontalPad),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final action in actions)
                      IconButton(
                        tooltip: action.tooltip,
                        onPressed: action.onPressed,
                        constraints: const BoxConstraints(
                          minWidth: _buttonSize,
                          minHeight: _buttonSize,
                        ),
                        padding: EdgeInsets.zero,
                        icon: Icon(
                          action.icon,
                          size: 22,
                          color: action.active ? activeColor : foreground,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final duration = motionDuration(context);
    final child = duration == Duration.zero
        ? bubble
        : TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 140),
            curve: Curves.easeOutCubic,
            builder: (context, t, child) => Opacity(
              opacity: t,
              child: Transform.scale(
                scale: 0.94 + 0.06 * t,
                alignment: placement.pointingDown
                    ? Alignment.bottomCenter
                    : Alignment.topCenter,
                child: child,
              ),
            ),
            child: bubble,
          );

    return Positioned(left: placement.left, top: placement.top, child: child);
  }
}

class _ToolbarBubblePainter extends CustomPainter {
  const _ToolbarBubblePainter({
    required this.fill,
    required this.border,
    required this.pointerX,
    required this.pointingDown,
    required this.dark,
  });

  final Color fill;
  final Color border;
  final double pointerX;
  final bool pointingDown;
  final bool dark;

  @override
  void paint(Canvas canvas, Size size) {
    final pillRect = Rect.fromLTWH(
      0,
      pointingDown ? 0 : _pointerHeight,
      size.width,
      size.height - _pointerHeight,
    );
    final pill = Path()
      ..addRRect(
        RRect.fromRectAndRadius(pillRect, const Radius.circular(AppRadii.card)),
      );

    final halfW = _pointerWidth / 2;
    final pointer = Path();
    if (pointingDown) {
      final baseY = pillRect.bottom - 1;
      pointer
        ..moveTo(pointerX - halfW, baseY)
        ..lineTo(pointerX, size.height)
        ..lineTo(pointerX + halfW, baseY)
        ..close();
    } else {
      final baseY = pillRect.top + 1;
      pointer
        ..moveTo(pointerX - halfW, baseY)
        ..lineTo(pointerX, 0)
        ..lineTo(pointerX + halfW, baseY)
        ..close();
    }

    final shape = Path.combine(PathOperation.union, pill, pointer);
    canvas.drawShadow(
      shape,
      Colors.black.withValues(alpha: dark ? 0.55 : 0.28),
      6,
      true,
    );
    canvas.drawPath(shape, Paint()..color = fill);
    canvas.drawPath(
      shape,
      Paint()
        ..color = border
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(_ToolbarBubblePainter old) =>
      old.fill != fill ||
      old.border != border ||
      old.pointerX != pointerX ||
      old.pointingDown != pointingDown ||
      old.dark != dark;
}

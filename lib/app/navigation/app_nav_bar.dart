/// The floating bar of the main tabs: a pill slides under the chosen one.
library;

import 'dart:math';
import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';

class AppNavItem {
  const AppNavItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class AppNavBar extends StatefulWidget {
  const AppNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onSelected,
  });

  final List<AppNavItem> items;
  final int index;
  final ValueChanged<int> onSelected;

  @override
  State<AppNavBar> createState() => _AppNavBarState();
}

class _AppNavBarState extends State<AppNavBar>
    with SingleTickerProviderStateMixin {
  static const _duration = Duration(milliseconds: 420);

  late final AnimationController _slide = AnimationController(
    vsync: this,
    duration: _duration,
    value: 1,
  );

  /// Where the pill's edges were when it last set off, in items from the start.
  late double _fromStart = widget.index.toDouble();
  late double _fromEnd = widget.index + 1;

  /// The edge in front moves first, so the pill stretches and then gathers.
  ({double start, double end}) _edges(int target) {
    final t = _slide.value;
    const front = Interval(0, .8, curve: Curves.easeOutCubic);
    const back = Interval(.12, 1, curve: Curves.easeInOutCubic);
    final ahead = target > _fromStart;
    return (
      start: lerpDouble(
        _fromStart,
        target,
        (ahead ? back : front).transform(t),
      )!,
      end: lerpDouble(
        _fromEnd,
        target + 1,
        (ahead ? front : back).transform(t),
      )!,
    );
  }

  @override
  void didUpdateWidget(AppNavBar old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    final now = _edges(old.index);
    _fromStart = now.start;
    _fromEnd = now.end;
    if (MediaQuery.disableAnimationsOf(context)) {
      _slide.value = 1;
    } else {
      _slide.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final motion = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 280);

    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: scheme.outlineVariant),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: dark ? .3 : .07),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.all(5),
            child: Material(
              type: MaterialType.transparency,
              // Five names share one row, so large text grows only so far.
              child: MediaQuery.withClampedTextScaling(
                maxScaleFactor: 1.3,
                child: _row(scheme.primary, motion),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(Color pill, Duration motion) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth / widget.items.length;
      return AnimatedBuilder(
        animation: _slide,
        builder: (context, _) {
          final edges = _edges(widget.index);
          return Stack(
            children: [
              PositionedDirectional(
                top: 0,
                bottom: 0,
                start: edges.start * width,
                width: (edges.end - edges.start) * width,
                child: DecoratedBox(
                  key: const ValueKey('nav-pill'),
                  decoration: BoxDecoration(
                    color: pill,
                    borderRadius: BorderRadius.circular(23),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, item) in widget.items.indexed)
                    Expanded(
                      child: _NavButton(
                        item: item,
                        selected: i == widget.index,
                        // How much of this place the pill is under.
                        cover:
                            (min(edges.end, i + 1.0) -
                                    max(edges.start, i * 1.0))
                                .clamp(0.0, 1.0),
                        duration: motion,
                        onTap: () => widget.onSelected(i),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      );
    },
  );
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.cover,
    required this.duration,
    required this.onTap,
  });

  final AppNavItem item;
  final bool selected;

  /// From 0 to 1: the colours turn as the pill passes, so they stay readable.
  final double cover;
  final Duration duration;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // The mark's amber on navy; the dark theme's pill is amber already.
    final iconOn = theme.brightness == Brightness.dark
        ? scheme.onPrimary
        : BrandPalette.amber;

    return Semantics(
      container: true,
      button: true,
      selected: selected,
      label: item.label,
      onTap: onTap,
      excludeSemantics: true,
      child: TactilePress(
        pressedScale: .92,
        child: InkWell(
          onTap: onTap,
          customBorder: const StadiumBorder(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                AnimatedScale(
                  scale: selected ? 1.12 : 1,
                  duration: duration,
                  curve: Curves.easeOutBack,
                  child: AnimatedSwitcher(
                    duration: duration,
                    transitionBuilder: (child, animation) => ScaleTransition(
                      scale: animation,
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: Icon(
                      selected ? item.selectedIcon : item.icon,
                      key: ValueKey(selected),
                      size: 23,
                      color: Color.lerp(scheme.onSurfaceVariant, iconOn, cover),
                    ),
                  ),
                ),
                const SizedBox(height: 3),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    item.label,
                    maxLines: 1,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: Color.lerp(
                        scheme.onSurfaceVariant,
                        scheme.onPrimary,
                        cover,
                      ),
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

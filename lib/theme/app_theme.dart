/// Brand-driven visual system for "ونس المسلم" (Navy, Ink, Cream, Amber,
/// Terracotta), with navy-based dark surfaces and reduced-motion-safe widgets.
library;

import 'package:material_ui/material_ui.dart';

import '../data/quran_models.dart';

const String kUiFont = 'PlexArabic';
const String kQuranFont = 'AmiriQuran';

/// The King Fahd Complex font, for ayat taken from the mushaf's own text.
const String kMushafFont = 'KfgqpcHafs';

/// Core brand colours derived from the app mark.
abstract final class BrandPalette {
  static const Color navy = Color(0xFF122240);
  static const Color ink = Color(0xFF223D56);
  static const Color cream = Color(0xFFF5F2EA);
  static const Color amber = Color(0xFFE3A468);
  static const Color terracotta = Color(0xFFA86535);
}

/// Standard corner radii across the app.
abstract final class AppRadii {
  static const double hero = 22;
  static const double card = 18;
  static const double tile = 14;
  static const double chip = 12;
  static const double pill = 999;
}

/// Colours that Material's [ColorScheme] has no role for.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.muted,
    required this.accent,
    required this.mushafPaper,
    required this.mushafInk,
    required this.ayahMarker,
    required this.mushafBar,
    required this.tajweed,
  });

  final Color muted;
  final Color accent;
  final Color mushafPaper;
  final Color mushafInk;
  final Color ayahMarker;
  final Color mushafBar;
  final Map<TajweedGroup, Color> tajweed;

  static const light = AppColors(
    muted: Color(0xFF516274),
    accent: BrandPalette.terracotta,
    mushafPaper: Color(0xFFFAF6EC),
    mushafInk: Color(0xFF171614),
    ayahMarker: Color(0xFF8C6843),
    mushafBar: Color(0xFFEFEAE0),
    tajweed: {
      TajweedGroup.madd: Color(0xFF137A3C),
      TajweedGroup.heavy: Color(0xFFB24D00),
      TajweedGroup.ghunnah: Color(0xFFB52367),
      TajweedGroup.natural: Color(0xFF1A5CA8),
      TajweedGroup.silent: Color(0xFF73716B),
    },
  );

  static const dark = AppColors(
    muted: Color(0xFF9FB0C4),
    accent: BrandPalette.amber,
    mushafPaper: Color(0xFF000000),
    mushafInk: Color(0xFFFFFFFF),
    ayahMarker: Color(0xFFFFFFFF),
    mushafBar: Color(0xFF1F2124),
    tajweed: {
      TajweedGroup.madd: Color(0xFF32E07A),
      TajweedGroup.heavy: Color(0xFFF59638),
      TajweedGroup.ghunnah: Color(0xFFF569A8),
      TajweedGroup.natural: Color(0xFF5CAEFF),
      TajweedGroup.silent: Color(0xFF8C9099),
    },
  );

  static AppColors of(BuildContext context) =>
      Theme.of(context).extension<AppColors>()!;

  @override
  AppColors copyWith() => this;

  @override
  AppColors lerp(AppColors? other, double t) =>
      other == null || t < 0.5 ? this : other;
}

/// The home prayer hero card follows the current prayer period while staying
ThemeData buildTheme(Brightness brightness) {
  final bool dark = brightness == Brightness.dark;
  final AppColors extra = dark ? AppColors.dark : AppColors.light;

  final ColorScheme scheme =
      ColorScheme.fromSeed(
        seedColor: BrandPalette.navy,
        brightness: brightness,
      ).copyWith(
        primary: dark ? BrandPalette.amber : BrandPalette.navy,
        onPrimary: dark ? BrandPalette.navy : const Color(0xFFFFFFFF),
        primaryContainer: dark ? BrandPalette.ink : const Color(0xFFE3EAF3),
        onPrimaryContainer: dark ? BrandPalette.cream : BrandPalette.navy,
        secondary: dark ? BrandPalette.amber : BrandPalette.terracotta,
        onSecondary: dark ? BrandPalette.navy : const Color(0xFFFFFFFF),
        secondaryContainer: dark
            ? const Color(0xFF332824)
            : const Color(0xFFF6E7D6),
        onSecondaryContainer: dark
            ? const Color(0xFFF5CCA0)
            : const Color(0xFF5D3418),
        tertiary: dark ? const Color(0xFF8BB3D9) : BrandPalette.ink,
        onTertiary: dark ? BrandPalette.navy : const Color(0xFFFFFFFF),
        surface: dark ? const Color(0xFF0B1528) : BrandPalette.cream,
        onSurface: dark ? BrandPalette.cream : BrandPalette.navy,
        onSurfaceVariant: extra.muted,
        surfaceContainerLowest: dark
            ? const Color(0xFF081020)
            : const Color(0xFFFFFFFF),
        surfaceContainerLow: dark ? BrandPalette.navy : const Color(0xFFFCFBF7),
        surfaceContainer: dark
            ? const Color(0xFF172B4D)
            : const Color(0xFFF0EBE0),
        surfaceContainerHigh: dark
            ? const Color(0xFF1D355B)
            : const Color(0xFFEAE3D5),
        surfaceContainerHighest: dark
            ? BrandPalette.ink
            : const Color(0xFFE2D9C8),
        outline: dark ? const Color(0xFF2B466B) : const Color(0xFFD9D0BF),
        outlineVariant: dark
            ? const Color(0xFF1F3556)
            : const Color(0xFFE7DFD0),
      );

  TextStyle style(double size, FontWeight weight, double height) => TextStyle(
    fontFamily: kUiFont,
    fontSize: size,
    fontWeight: weight,
    height: height,
    letterSpacing: 0, // Any tracking breaks Arabic joining.
    color: scheme.onSurface,
  );

  final TextTheme text = TextTheme(
    displayLarge: style(46, FontWeight.w700, 1.15),
    displayMedium: style(38, FontWeight.w700, 1.18),
    displaySmall: style(32, FontWeight.w700, 1.2),
    headlineLarge: style(28, FontWeight.w700, 1.3),
    headlineMedium: style(24, FontWeight.w700, 1.32),
    headlineSmall: style(20, FontWeight.w700, 1.35),
    titleLarge: style(18, FontWeight.w700, 1.36),
    titleMedium: style(15, FontWeight.w600, 1.4),
    titleSmall: style(14, FontWeight.w600, 1.4),
    bodyLarge: style(15, FontWeight.w400, 1.6),
    bodyMedium: style(13.5, FontWeight.w400, 1.5),
    bodySmall: style(12, FontWeight.w400, 1.48),
    labelLarge: style(14, FontWeight.w600, 1.35),
    labelMedium: style(12, FontWeight.w500, 1.35),
    labelSmall: style(11, FontWeight.w500, 1.35),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    fontFamily: kUiFont,
    textTheme: text,
    extensions: [extra],
    appBarTheme: AppBarTheme(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: text.headlineSmall,
    ),
    cardTheme: CardThemeData(
      color: scheme.surfaceContainerLow,
      elevation: 0,
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
        side: BorderSide(color: scheme.outlineVariant),
      ),
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: scheme.outline,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadii.hero),
        ),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: scheme.surfaceContainerLow,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: dark ? BrandPalette.ink : BrandPalette.navy,
      contentTextStyle: text.bodyMedium?.copyWith(color: BrandPalette.cream),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
      ),
    ),
    dividerTheme: DividerThemeData(
      color: scheme.outlineVariant,
      thickness: 1,
      space: 1,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.tile),
        ),
        textStyle: text.labelLarge,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(48, 48),
        side: BorderSide(color: scheme.outline),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.tile),
        ),
        textStyle: text.labelLarge,
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        minimumSize: const Size(48, 48),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.chip),
        ),
        textStyle: text.labelLarge,
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(
        minimumSize: const Size(48, 48),
        selectedBackgroundColor: scheme.primary,
        selectedForegroundColor: scheme.onPrimary,
        backgroundColor: scheme.surfaceContainer,
        foregroundColor: scheme.onSurface,
        side: BorderSide(color: scheme.outlineVariant),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.tile),
        ),
      ),
    ),
    inputDecorationTheme: InputDecorationThemeData(
      filled: true,
      fillColor: scheme.surfaceContainerLow,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    ),
    switchTheme: SwitchThemeData(
      // The default "off" colours use the pale card outline and look disabled.
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return scheme.onPrimary;
        if (states.contains(WidgetState.disabled)) return null;
        return extra.muted;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected) ||
            states.contains(WidgetState.disabled)) {
          return null;
        }
        return extra.muted;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return scheme.primary;
        return null;
      }),
    ),
    listTileTheme: ListTileThemeData(
      iconColor: scheme.primary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.tile),
      ),
    ),
  );
}

/// Subtle staggered fade-and-rise entrance that immediately yields its child
/// without animation when [MediaQuery.disableAnimationsOf] is true.
class RevealIn extends StatefulWidget {
  const RevealIn({
    super.key,
    required this.child,
    this.order = 0,
    this.offsetY = 12,
  });

  final Widget child;
  final int order;
  final double offsetY;

  @override
  State<RevealIn> createState() => _RevealInState();
}

class _RevealInState extends State<RevealIn>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.disableAnimationsOf(context)) return;

    final int delayMs = (widget.order * 35).clamp(0, 175);
    final int totalMs = 240 + delayMs;
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: totalMs),
    )..forward();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final AnimationController? controller = _controller;
    if (controller == null || MediaQuery.disableAnimationsOf(context)) {
      return widget.child;
    }
    final int delayMs = (widget.order * 35).clamp(0, 175);
    final int totalMs = 240 + delayMs;
    final double begin = totalMs == 0 ? 0.0 : delayMs / totalMs;
    final Animation<double> curve = CurvedAnimation(
      parent: controller,
      curve: Interval(begin, 1.0, curve: Curves.easeOutCubic),
    );
    return AnimatedBuilder(
      animation: curve,
      child: widget.child,
      builder: (BuildContext context, Widget? child) {
        final double v = curve.value;
        return Opacity(
          opacity: v,
          child: Transform.translate(
            offset: Offset(0, widget.offsetY * (1 - v)),
            child: child,
          ),
        );
      },
    );
  }
}

/// Gentle press scale feedback that disables itself when reduced motion is on.
class TactilePress extends StatefulWidget {
  const TactilePress({
    super.key,
    required this.child,
    this.pressedScale = 0.985,
  });

  final Widget child;
  final double pressedScale;

  @override
  State<TactilePress> createState() => _TactilePressState();
}

class _TactilePressState extends State<TactilePress> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return widget.child;
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _pressed ? widget.pressedScale : 1.0,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Shared section heading with optional trailing action for consistent
/// visual rhythm across Home and pushed section screens.
class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.action, this.icon});

  final String title;
  final Widget? action;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final AppColors extra = AppColors.of(context);
    return Row(
      children: [
        if (icon != null) ...[
          Icon(icon, size: 18, color: extra.accent),
          const SizedBox(width: 8),
        ],
        Expanded(child: Text(title, style: theme.textTheme.titleMedium)),
        ?action,
      ],
    );
  }
}

/// Tinted squircle icon container used in cards and navigation tiles.
class IconBadge extends StatelessWidget {
  const IconBadge({
    super.key,
    required this.icon,
    this.backgroundColor,
    this.foregroundColor,
    this.size = 44,
    this.iconSize = 22,
    this.radius = 14,
  });

  final IconData icon;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final double size;
  final double iconSize;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor ?? scheme.primaryContainer,
        borderRadius: BorderRadius.circular(radius),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: foregroundColor ?? scheme.onPrimaryContainer,
      ),
    );
  }
}

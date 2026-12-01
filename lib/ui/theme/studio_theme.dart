import 'package:flutter/material.dart';

/// Strict 4pt/8pt spatial rhythm tokens used across all studio panels and modals.
class StudioSpace {
  StudioSpace._();

  static const double xs = 4.0;
  static const double sm = 8.0;
  static const double md = 12.0;
  static const double lg = 16.0;
  static const double xl = 24.0;
}

/// Concentric corner radius hierarchy (Linearity Curve / Move geometry):
/// `island (20dp)` -> `card (14dp)` -> `control (10dp)` -> `pill (8dp)` -> `chip (6dp)`.
class StudioRadius {
  StudioRadius._();

  static const double island = 20.0;
  static const double card = 14.0;
  static const double control = 10.0;
  static const double pill = 8.0;
  static const double chip = 6.0;
}

/// Tactile tablet-first sizing constants (generous touch/stylus ergonomics).
class StudioSize {
  StudioSize._();

  static const double touchTarget = 40.0;
  static const double inputHeight = 36.0;
  static const double topBarHeight = 52.0;
  static const double toolDockWidth = 60.0;
  static const double inspectorWidth = 304.0;
  static const double rulerThickness = 20.0;
}

/// Semantic typography scale built on bundled offline `Inter` (UI) and
/// `JetBrainsMono` (tabular numeric readouts, timecodes, hex, and code).
class StudioText {
  StudioText._();

  static const String sansFamily = 'Inter';
  static const String monoFamily = 'JetBrainsMono';

  static const TextStyle displayTitle = TextStyle(
    fontFamily: sansFamily,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.5,
    height: 1.2,
    color: StudioTheme.textPrimary,
  );

  static const TextStyle screenTitle = TextStyle(
    fontFamily: sansFamily,
    fontSize: 16,
    fontWeight: FontWeight.w700,
    letterSpacing: -0.2,
    color: StudioTheme.textPrimary,
  );

  static const TextStyle sectionHeader = TextStyle(
    fontFamily: sansFamily,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.1,
    color: StudioTheme.textSecondary,
  );

  static const TextStyle body = TextStyle(
    fontFamily: sansFamily,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    color: StudioTheme.textPrimary,
  );

  static const TextStyle label = TextStyle(
    fontFamily: sansFamily,
    fontSize: 12,
    fontWeight: FontWeight.w600,
    color: StudioTheme.textPrimary,
  );

  static const TextStyle caption = TextStyle(
    fontFamily: sansFamily,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    color: StudioTheme.textSecondary,
  );

  static const TextStyle monoReadout = TextStyle(
    fontFamily: monoFamily,
    fontSize: 11.5,
    fontWeight: FontWeight.w600,
    fontFeatures: [FontFeature.tabularFigures()],
    color: StudioTheme.textPrimary,
  );

  static const TextStyle monoSmall = TextStyle(
    fontFamily: monoFamily,
    fontSize: 10,
    fontWeight: FontWeight.w500,
    fontFeatures: [FontFeature.tabularFigures()],
    color: StudioTheme.textSecondary,
  );
}

/// Linearity Curve / Move Dark Creative Studio Design System:
/// - **Carbon Graphite Neutral Foundation (85%)**: Pure neutral dark zinc/graphite (`#0B0C0E` canvas void,
///   `#121317` panel surface, `#191B20` soft tonal fill, `#20232A` elevated pill).
/// - **Electric Indigo / Violet Interactive Harmony (12%)**: `#6366F1` primary indigo & `#818CF8` periwinkle
///   for active tools, selection gizmos, motion trajectory curves, and focus states.
/// - **Coral-Rose Focal & Keyframe Accent (3%)**: `#F43F5E` coral-rose & `#FB7185` soft rose
///   for keyframe diamonds (`◆`), `● Auto-Key` recording indicators, and primary CTAs.
/// - **120Hz-Safe Dark Smoked Glassmorphism**: Translucent diagonal carbon gradients with `1px` specular rims.
class StudioTheme {
  StudioTheme._();

  // --- Carbon Graphite Foundation (85% Tonal Surfaces) ---
  static const Color obsidianVoid = Color(0xFF0B0C0E);
  static const Color obsidianSurface = Color(0xFF121317);
  static const Color obsidianElevated = Color(0xFF191B20);
  static const Color obsidianCard = Color(0xFF20232A);
  /// Subtle tonal hairline used only where structural separation is needed.
  static const Color obsidianBorder = Color(0xFF1A1C22);
  static const Color obsidianBorderBright = Color(0xFF262932);

  // --- 120Hz-Safe Dark Smoked Glassmorphism Tokens ---
  static const Color glassSurfaceTop = Color(0xDE181A22);
  static const Color glassSurfaceBottom = Color(0xCC111217);
  static const Color glassElevatedFill = Color(0xB81D2028);
  static const Color glassRecessedFill = Color(0x9E0B0C0E);
  static const Color glassRimBorder = Color(0x22FFFFFF);
  static const Color glassRimSubtle = Color(0x14FFFFFF);
  static const Color glassIndigoTint = Color(0x336366F1);
  static const Color glassCoralTint = Color(0x33F43F5E);

  // --- Electric Indigo / Violet (12% Interactive & Selection Harmony) ---
  static const Color accentCyan = Color(0xFF6366F1);
  static const Color accentCyanBright = Color(0xFF818CF8);
  static const Color accentCyanSurface = Color(0xFF1E1F36);

  // --- Coral-Rose Focal Accent (3% Keyframes, Play & Primary CTAs) ---
  static const Color accentAmber = Color(0xFFF43F5E);
  static const Color accentAmberBright = Color(0xFFFB7185);
  static const Color accentAmberSurface = Color(0xFF2D1620);

  // --- Neutral Zinc Typography & Semantic Status ---
  static const Color textPrimary = Color(0xFFF4F4F6);
  static const Color textSecondary = Color(0xFF9E9EA9);
  static const Color textMuted = Color(0xFF5E5F6E);
  static const Color dangerCrimson = Color(0xFFEF4444);
  static const Color successEmerald = Color(0xFF10B981);

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      useMaterial3: true,
      fontFamily: StudioText.sansFamily,
      scaffoldBackgroundColor: obsidianVoid,
      canvasColor: obsidianSurface,
      dividerColor: obsidianBorder,
      splashColor: Colors.transparent,
      highlightColor: Colors.transparent,
      colorScheme: const ColorScheme.dark(
        primary: accentCyan,
        onPrimary: Colors.white,
        secondary: accentAmber,
        onSecondary: Colors.white,
        surface: obsidianSurface,
        onSurface: textPrimary,
        error: dangerCrimson,
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: accentCyan,
        inactiveTrackColor: obsidianCard,
        thumbColor: textPrimary,
        overlayColor: accentCyan.withValues(alpha: 0.16),
        trackHeight: 4.0,
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 7.5,
          elevation: 3.0,
        ),
        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14.0),
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: obsidianSurface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: StudioSize.topBarHeight,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: obsidianSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(StudioRadius.island),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: obsidianElevated,
        elevation: 14,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(StudioRadius.card),
          side: const BorderSide(color: glassRimBorder, width: 1.0),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: obsidianElevated,
        contentTextStyle: StudioText.body.copyWith(fontSize: 12.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(StudioRadius.control),
          side: const BorderSide(color: glassRimSubtle, width: 1.0),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: obsidianCard,
          borderRadius: BorderRadius.circular(StudioRadius.pill),
          border: Border.all(color: glassRimSubtle, width: 0.8),
        ),
        textStyle: StudioText.caption.copyWith(color: textPrimary),
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// Linear / Rive / Figma Dark Creative Studio Design System:
/// - **Carbon Graphite Neutral Foundation (85%)**: Pure neutral dark zinc/graphite (`#0B0C0E` canvas void,
///   `#121317` panel surface, `#191B20` soft tonal fill, `#22252C` hover/elevated pill) — zero muddy blue/teal cast.
/// - **Electric Indigo / Violet Interactive Harmony (12%)**: `#6366F1` primary indigo & `#818CF8` bright periwinkle
///   for active tools, selection gizmos, motion trajectory curves, and focus states.
/// - **Coral-Rose Focal & Keyframe Accent (3%)**: `#F43F5E` vibrant coral-rose & `#FB7185` soft rose
///   for keyframe diamonds (`◆`), `● Auto-Key` recording indicators, and primary CTAs.
/// - **Borderless Matte Architecture**: Tonal surface contrast replaces noisy 1px box outlines.
class StudioTheme {
  StudioTheme._();

  // --- Carbon Graphite Foundation (85% Tonal Surfaces) ---
  static const Color obsidianVoid = Color(0xFF0B0C0E);
  static const Color obsidianSurface = Color(0xFF121317);
  static const Color obsidianElevated = Color(0xFF191B20);
  static const Color obsidianCard = Color(0xFF20232A);
  /// Subtle tonal hairline used only where structural separation is needed (practically invisible `#1A1C22`).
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
      appBarTheme: const AppBarTheme(
        backgroundColor: obsidianSurface,
        foregroundColor: textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        toolbarHeight: 48,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: obsidianSurface,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: obsidianElevated,
        elevation: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: obsidianElevated,
        contentTextStyle: const TextStyle(
          color: textPrimary,
          fontSize: 12.5,
          fontWeight: FontWeight.w500,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: obsidianCard,
          borderRadius: BorderRadius.circular(7),
        ),
        textStyle: const TextStyle(
          color: textPrimary,
          fontSize: 11.5,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }
}

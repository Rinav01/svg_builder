import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../theme/studio_theme.dart';

/// 120Hz-Safe Dark Smoked Glassmorphism container for floating studio islands,
/// tool capsules, inspector cards, and HUD pills.
///
/// Combines:
/// 1. Translucent smoked carbon-graphite diagonal gradient (`80%–87%` alpha).
/// 2. `1px` specular light-catching glass rim (`#22FFFFFF`) for crisp separation over `#0B0C0E`.
/// 3. Optional optical [BackdropFilter] frosted blur (`sigma: 14`) that automatically
///    bypasses the GPU framebuffer blur pass when [enableBlur] is `false` (e.g. during
///    120Hz active stylus inking or >100-node stress playback) so framerate never drops.
class GlassPod extends StatelessWidget {
  const GlassPod({
    super.key,
    required this.child,
    this.borderRadius = 16.0,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.enableBlur = true,
    this.blurSigma = 14.0,
    this.tintColor,
    this.rimColor,
    this.boxShadow,
  });

  final Widget child;
  final double borderRadius;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final bool enableBlur;
  final double blurSigma;
  final Color? tintColor;
  final Color? rimColor;
  final List<BoxShadow>? boxShadow;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    final topColor = tintColor != null
        ? Color.alphaBlend(tintColor!, StudioTheme.glassSurfaceTop)
        : StudioTheme.glassSurfaceTop;
    final bottomColor = tintColor != null
        ? Color.alphaBlend(tintColor!.withValues(alpha: 0.12), StudioTheme.glassSurfaceBottom)
        : StudioTheme.glassSurfaceBottom;

    Widget surface = Container(
      width: width,
      height: height,
      padding: padding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topColor, bottomColor],
        ),
        borderRadius: radius,
        border: Border.all(
          color: rimColor ?? StudioTheme.glassRimBorder,
          width: 1.0,
        ),
      ),
      child: child,
    );

    if (enableBlur && blurSigma > 0) {
      surface = ClipRRect(
        borderRadius: radius,
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
          child: surface,
        ),
      );
    } else {
      surface = ClipRRect(
        borderRadius: radius,
        child: surface,
      );
    }

    return Container(
      margin: margin,
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: boxShadow ??
            const [
              BoxShadow(
                color: Color(0x80000000),
                blurRadius: 22,
                offset: Offset(0, 8),
              ),
            ],
      ),
      child: surface,
    );
  }
}

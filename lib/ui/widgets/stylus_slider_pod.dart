import 'package:flutter/material.dart';
import '../editor_controller.dart';
import '../theme/studio_theme.dart';
import 'glass_pod.dart';
import 'studio_feedback.dart';

/// Procreate-style left-edge vertical smoked-glass Brush Size & Opacity thumb sliders.
///
/// Designed for the non-dominant thumb on Android tablets so artists can scrub
/// stroke weight (`1–48px`) and brush opacity (`10–100%`) at 120Hz without lifting
/// the S Pen from the artboard.
class StylusSliderPod extends StatefulWidget {
  const StylusSliderPod({
    super.key,
    required this.controller,
  });

  final EditorController controller;

  @override
  State<StylusSliderPod> createState() => _StylusSliderPodState();
}

class _StylusSliderPodState extends State<StylusSliderPod> {
  bool _scrubbingSize = false;
  bool _scrubbingOpacity = false;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final sizeNorm = ((widget.controller.brushSize - 1.0) / 47.0).clamp(0.0, 1.0);
        final color = widget.controller.primaryColor;
        final opacityNorm = (color.alpha / 255.0).clamp(0.1, 1.0);
        final opacityPct = (opacityNorm * 100).round();

        return Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            GlassPod(
              width: 40,
              height: 224,
              borderRadius: StudioRadius.pill,
              enableBlur: false,
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 7),
              child: Column(
                children: [
                  // Top Track: Stroke Size (1..48 px)
                  const Icon(Icons.lens_outlined, size: 11, color: StudioTheme.accentCyanBright),
                  const SizedBox(height: 5),
                  Expanded(
                    child: _VerticalGlassTrack(
                      value: sizeNorm,
                      fillColor: StudioTheme.accentCyanBright,
                      onStart: () {
                        StudioHaptics.selection();
                        setState(() => _scrubbingSize = true);
                      },
                      onChanged: (v) {
                        widget.controller.brushSize = 1.0 + v * 47.0;
                      },
                      onEnd: () => setState(() => _scrubbingSize = false),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(height: 1, width: 16, color: StudioTheme.glassRimSubtle),
                  const SizedBox(height: 8),
                  // Bottom Track: Opacity (10..100%)
                  Expanded(
                    child: _VerticalGlassTrack(
                      value: (opacityNorm - 0.1) / 0.9,
                      fillColor: StudioTheme.accentAmberBright,
                      onStart: () {
                        StudioHaptics.selection();
                        setState(() => _scrubbingOpacity = true);
                      },
                      onChanged: (v) {
                        final alpha = ((0.1 + v * 0.9) * 255.0).round().clamp(26, 255);
                        widget.controller.primaryColor = widget.controller.primaryColor.withAlpha(alpha);
                      },
                      onEnd: () => setState(() => _scrubbingOpacity = false),
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Icon(Icons.opacity_rounded, size: 11, color: StudioTheme.accentAmberBright),
                ],
              ),
            ),

            // Live Floating Preview Bubble while scrubbing Size or Opacity
            if (_scrubbingSize || _scrubbingOpacity) ...[
              const SizedBox(width: 10),
              GlassPod(
                borderRadius: StudioRadius.card,
                enableBlur: false,
                rimColor: (_scrubbingSize
                        ? StudioTheme.accentCyanBright
                        : StudioTheme.accentAmberBright)
                    .withValues(alpha: 0.45),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_scrubbingSize) ...[
                      Container(
                        width: widget.controller.brushSize.clamp(6.0, 28.0),
                        height: widget.controller.brushSize.clamp(6.0, 28.0),
                        decoration: BoxDecoration(
                          color: Color(color.value),
                          shape: BoxShape.circle,
                          border: Border.all(color: StudioTheme.textPrimary, width: 1.0),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Text(
                        'SIZE  ${widget.controller.brushSize.round()} px',
                        style: StudioText.monoSmall.copyWith(
                          color: StudioTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ] else ...[
                      Icon(
                        Icons.opacity_rounded,
                        size: 14,
                        color: StudioTheme.accentAmberBright,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'OPACITY  $opacityPct%',
                        style: StudioText.monoSmall.copyWith(
                          color: StudioTheme.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _VerticalGlassTrack extends StatelessWidget {
  const _VerticalGlassTrack({
    required this.value,
    required this.fillColor,
    required this.onStart,
    required this.onChanged,
    required this.onEnd,
  });

  final double value;
  final Color fillColor;
  final VoidCallback onStart;
  final ValueChanged<double> onChanged;
  final VoidCallback onEnd;

  void _handleLocalY(double localY, double height) {
    if (height <= 0) return;
    final norm = (1.0 - (localY / height)).clamp(0.0, 1.0);
    onChanged(norm);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final h = constraints.maxHeight;
        final clamped = value.clamp(0.0, 1.0);
        final fillH = (h * clamped).clamp(4.0, h);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onVerticalDragStart: (d) {
            onStart();
            _handleLocalY(d.localPosition.dy, h);
          },
          onVerticalDragUpdate: (d) => _handleLocalY(d.localPosition.dy, h),
          onVerticalDragEnd: (_) => onEnd(),
          onVerticalDragCancel: onEnd,
          onTapDown: (d) {
            onStart();
            _handleLocalY(d.localPosition.dy, h);
          },
          onTapUp: (_) => onEnd(),
          child: Center(
            child: Container(
              width: 10,
              height: h,
              decoration: BoxDecoration(
                color: StudioTheme.glassRecessedFill,
                borderRadius: BorderRadius.circular(5),
                border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.7),
              ),
              alignment: Alignment.bottomCenter,
              child: Container(
                width: 10,
                height: fillH,
                decoration: BoxDecoration(
                  color: fillColor,
                  borderRadius: BorderRadius.circular(5),
                  boxShadow: [
                    BoxShadow(
                      color: fillColor.withValues(alpha: 0.4),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

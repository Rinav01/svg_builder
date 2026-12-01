import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/core.dart';
import '../../render/document_painter.dart';
import '../theme/studio_theme.dart';
import 'glass_pod.dart';

/// Affinity Designer / Photoshop iPad-style floating Navigator Minimap.
///
/// Appears automatically when zoomed in (`>= 140%`) so artists can see the full
/// artboard overview and drag the Electric Indigo viewport box to pan instantly.
class CanvasNavigatorMinimap extends StatelessWidget {
  const CanvasNavigatorMinimap({
    super.key,
    required this.document,
    required this.viewportSize,
    required this.viewportOffset,
    required this.viewportScale,
    required this.onPanToDocCenter,
    required this.onDismiss,
  });

  final Document document;
  final Size viewportSize;
  final Offset viewportOffset;
  final double viewportScale;
  final ValueChanged<Offset> onPanToDocCenter;
  final VoidCallback onDismiss;

  static const double _podWidth = 172.0;
  static const double _podHeight = 132.0;
  static const double _stagePadding = 8.0;
  static const double _headerHeight = 22.0;

  @override
  Widget build(BuildContext context) {
    final docW = math.max(1.0, document.width);
    final docH = math.max(1.0, document.height);
    final availW = _podWidth - _stagePadding * 2;
    final availH = _podHeight - _headerHeight - _stagePadding * 2;
    final fitScale = math.min(availW / docW, availH / docH);
    final mapW = docW * fitScale;
    final mapH = docH * fitScale;

    // Visible document rectangle in document coordinates
    final visLeft = (-viewportOffset.dx) / viewportScale;
    final visTop = (-viewportOffset.dy) / viewportScale;
    final visW = viewportSize.width / viewportScale;
    final visH = viewportSize.height / viewportScale;

    final boxRect = Rect.fromLTWH(
      (visLeft * fitScale).clamp(0.0, mapW),
      (visTop * fitScale).clamp(0.0, mapH),
      (visW * fitScale).clamp(8.0, mapW),
      (visH * fitScale).clamp(8.0, mapH),
    );

    void panFromLocal(Offset localPos) {
      final docX = (localPos.dx / fitScale).clamp(0.0, docW);
      final docY = (localPos.dy / fitScale).clamp(0.0, docH);
      onPanToDocCenter(Offset(docX, docY));
    }

    return GlassPod(
      width: _podWidth,
      height: _podHeight,
      borderRadius: StudioRadius.card,
      enableBlur: false,
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          // Slim Minimap Header
          Container(
            height: _headerHeight,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: StudioTheme.glassRimSubtle, width: 0.7),
              ),
            ),
            child: Row(
              children: [
                Text(
                  'NAVIGATOR',
                  style: StudioText.monoSmall.copyWith(
                    fontSize: 9,
                    color: StudioTheme.textMuted,
                    letterSpacing: 0.8,
                  ),
                ),
                const Spacer(),
                Text(
                  '${(viewportScale * 100).round()}%',
                  style: StudioText.monoSmall.copyWith(
                    fontSize: 9,
                    color: StudioTheme.accentCyanBright,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                InkWell(
                  onTap: onDismiss,
                  borderRadius: BorderRadius.circular(4),
                  child: const Icon(Icons.close_rounded, size: 12, color: StudioTheme.textMuted),
                ),
              ],
            ),
          ),

          // Interactive Miniature Stage + Viewport Box
          Expanded(
            child: Center(
              child: GestureDetector(
                onTapDown: (d) => panFromLocal(d.localPosition),
                onPanUpdate: (d) => panFromLocal(d.localPosition),
                child: SizedBox(
                  width: mapW,
                  height: mapH,
                  child: Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: document.background != null
                              ? Color(document.background!.value)
                              : StudioTheme.obsidianSurface,
                          borderRadius: BorderRadius.circular(4),
                          border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                        ),
                        clipBehavior: Clip.hardEdge,
                        child: FittedBox(
                          fit: BoxFit.contain,
                          child: SizedBox(
                            width: docW,
                            height: docH,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                painter: DocumentPainter(
                                  document: document,
                                  showArtboardFrame: false,
                                  drawSelectionHandles: false,
                                  clipToArtboard: true,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      // Electric Indigo Live Viewport Rectangle
                      Positioned.fromRect(
                        rect: boxRect,
                        child: Container(
                          decoration: BoxDecoration(
                            color: StudioTheme.accentCyan.withValues(alpha: 0.16),
                            borderRadius: BorderRadius.circular(2),
                            border: Border.all(
                              color: StudioTheme.accentCyanBright,
                              width: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

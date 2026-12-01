import 'dart:math' as math;
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../core/core.dart' hide StrokeCap, StrokeJoin;
import '../ui/theme/studio_theme.dart';

/// Paints a subtle zoom-adaptive dot-matrix across the infinite `#0B0C0E` canvas void
/// so panning and zooming feel spatially anchored without competing with artwork.
class InfiniteDotVoidPainter extends CustomPainter {
  const InfiniteDotVoidPainter({
    required this.viewportOffset,
    required this.viewportScale,
  });

  final Offset viewportOffset;
  final double viewportScale;

  @override
  void paint(Canvas canvas, Size size) {
    // Choose a clean doc-space spacing so screen-space dots stay between 20dp and 44dp apart
    double docStep = 32.0;
    while (docStep * viewportScale < 20.0) {
      docStep *= 2.0;
    }
    while (docStep * viewportScale > 44.0) {
      docStep /= 2.0;
    }

    final screenStep = docStep * viewportScale;
    if (screenStep < 12.0) return;

    final startX = viewportOffset.dx % screenStep;
    final startY = viewportOffset.dy % screenStep;

    final dotPaint = Paint()
      ..color = const Color(0xFF1D202A)
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round;

    final points = <Offset>[];
    for (double x = startX; x < size.width; x += screenStep) {
      for (double y = startY; y < size.height; y += screenStep) {
        points.add(Offset(x, y));
      }
    }
    if (points.isNotEmpty) {
      canvas.drawPoints(ui.PointMode.points, points, dotPaint);
    }
  }

  @override
  bool shouldRepaint(covariant InfiniteDotVoidPainter old) =>
      old.viewportOffset != viewportOffset || old.viewportScale != viewportScale;
}

/// Sleek top & left screen-space coordinate rulers in `JetBrainsMono` with
/// zoom-adaptive tick intervals and a live Electric Indigo highlight band
/// projecting the selected object's exact X/Y span.
class CanvasRulersPainter extends CustomPainter {
  const CanvasRulersPainter({
    required this.viewportOffset,
    required this.viewportScale,
    this.selectionWorldBounds,
  });

  final Offset viewportOffset;
  final double viewportScale;
  final Bounds? selectionWorldBounds;

  static const double thickness = StudioSize.rulerThickness;

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = const Color(0xCC111217);
    final rimPaint = Paint()
      ..color = StudioTheme.glassRimSubtle
      ..strokeWidth = 0.8;

    // Top & Left Ruler Strips
    canvas.drawRect(Rect.fromLTWH(thickness, 0, size.width - thickness, thickness), bgPaint);
    canvas.drawRect(Rect.fromLTWH(0, thickness, thickness, size.height - thickness), bgPaint);
    // Corner origin square
    canvas.drawRect(const Rect.fromLTWH(0, 0, thickness, thickness), Paint()..color = const Color(0xE615171F));

    // Selection span projection bands (Electric Indigo tint)
    if (selectionWorldBounds != null && !selectionWorldBounds!.isEmpty) {
      final b = selectionWorldBounds!;
      final spanPaint = Paint()..color = StudioTheme.accentCyan.withValues(alpha: 0.28);
      final leftScreen = (b.left * viewportScale + viewportOffset.dx).clamp(thickness, size.width);
      final rightScreen = (b.right * viewportScale + viewportOffset.dx).clamp(thickness, size.width);
      if (rightScreen > leftScreen) {
        canvas.drawRect(Rect.fromLTRB(leftScreen, 0, rightScreen, thickness), spanPaint);
      }

      final topScreen = (b.top * viewportScale + viewportOffset.dy).clamp(thickness, size.height);
      final bottomScreen = (b.bottom * viewportScale + viewportOffset.dy).clamp(thickness, size.height);
      if (bottomScreen > topScreen) {
        canvas.drawRect(Rect.fromLTRB(0, topScreen, thickness, bottomScreen), spanPaint);
      }
    }

    // Choose human-friendly major step (10, 25, 50, 100, 200, 500...)
    const candidates = [10.0, 25.0, 50.0, 100.0, 200.0, 500.0, 1000.0];
    double majorDoc = 100.0;
    for (final c in candidates) {
      if (c * viewportScale >= 56.0) {
        majorDoc = c;
        break;
      }
    }
    final minorDoc = majorDoc / 5.0;

    final majorTickPaint = Paint()
      ..color = const Color(0xFF525566)
      ..strokeWidth = 1.0;
    final minorTickPaint = Paint()
      ..color = const Color(0xFF2B2E3A)
      ..strokeWidth = 0.8;

    final labelStyle = StudioText.monoSmall.copyWith(
      fontSize: 8.5,
      color: const Color(0xFF7B7E8F),
    );

    // Top Horizontal Ruler Ticks
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(thickness, 0, size.width - thickness, thickness));
    final minDocX = ((thickness - viewportOffset.dx) / viewportScale / minorDoc).floor() * minorDoc;
    final maxDocX = (size.width - viewportOffset.dx) / viewportScale;
    for (double dx = minDocX; dx <= maxDocX; dx += minorDoc) {
      final sx = dx * viewportScale + viewportOffset.dx;
      final isMajor = ((dx / majorDoc).round() * majorDoc - dx).abs() < 1e-3;
      canvas.drawLine(
        Offset(sx, isMajor ? thickness - 9 : thickness - 4),
        Offset(sx, thickness),
        isMajor ? majorTickPaint : minorTickPaint,
      );
      if (isMajor) {
        final tp = TextPainter(
          text: TextSpan(text: '${dx.round()}', style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(sx + 3, 2));
      }
    }
    canvas.restore();

    // Left Vertical Ruler Ticks
    canvas.save();
    canvas.clipRect(Rect.fromLTWH(0, thickness, thickness, size.height - thickness));
    final minDocY = ((thickness - viewportOffset.dy) / viewportScale / minorDoc).floor() * minorDoc;
    final maxDocY = (size.height - viewportOffset.dy) / viewportScale;
    for (double dy = minDocY; dy <= maxDocY; dy += minorDoc) {
      final sy = dy * viewportScale + viewportOffset.dy;
      final isMajor = ((dy / majorDoc).round() * majorDoc - dy).abs() < 1e-3;
      canvas.drawLine(
        Offset(isMajor ? thickness - 9 : thickness - 4, sy),
        Offset(thickness, sy),
        isMajor ? majorTickPaint : minorTickPaint,
      );
      if (isMajor) {
        final tp = TextPainter(
          text: TextSpan(text: '${dy.round()}', style: labelStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        canvas.save();
        canvas.translate(2, sy + tp.width + 3);
        canvas.rotate(-math.pi / 2);
        tp.paint(canvas, Offset.zero);
        canvas.restore();
      }
    }
    canvas.restore();

    // Crisp rim lines separating rulers from canvas
    canvas.drawLine(Offset(0, thickness), Offset(size.width, thickness), rimPaint);
    canvas.drawLine(Offset(thickness, 0), Offset(thickness, size.height), rimPaint);
  }

  @override
  bool shouldRepaint(covariant CanvasRulersPainter old) =>
      old.viewportOffset != viewportOffset ||
      old.viewportScale != viewportScale ||
      old.selectionWorldBounds != selectionWorldBounds;
}

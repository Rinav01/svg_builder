import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/core.dart' hide StrokeCap, StrokeJoin;
import '../ui/editor_controller.dart';
import '../ui/theme/studio_theme.dart';
import '../ui/transform_handles.dart';

/// Paints Figma/Rive/SVGator-grade screen-space selection bounding boxes, on-canvas
/// motion trajectory curves with velocity dots and keyframe timestamp diamonds,
/// crisp white corner handles with cyan strokes, a clean top rotation handle,
/// a compact bottom dimension pill, smart alignment guides, and rubber-band marquee selection.
class SelectionOverlayPainter extends CustomPainter {
  SelectionOverlayPainter({
    required this.document,
    required this.selectedNodeIds,
    required this.isNodeEditMode,
    required this.viewportOffset,
    required this.viewportScale,
    this.baseDocument,
    this.showMotionPaths = true,
    this.smartGuides = const [],
    this.marqueeBounds,
  });

  final Document document;
  final Set<String> selectedNodeIds;
  final bool isNodeEditMode;
  final Offset viewportOffset;
  final double viewportScale;
  final Document? baseDocument;
  final bool showMotionPaths;
  final List<SmartGuide> smartGuides;
  final Bounds? marqueeBounds;

  Offset _docToScreen(Vec2 docPt) {
    return Offset(
      docPt.x * viewportScale + viewportOffset.dx,
      docPt.y * viewportScale + viewportOffset.dy,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (smartGuides.isNotEmpty) {
      _paintSmartGuides(canvas);
    }
    if (showMotionPaths && selectedNodeIds.isNotEmpty && baseDocument != null) {
      _paintMotionTrajectoryPaths(canvas, baseDocument!);
    }
    if (selectedNodeIds.isNotEmpty) {
      _paintScreenSpaceSelections(canvas);
    }
    if (marqueeBounds != null && !marqueeBounds!.isEmpty) {
      _paintMarquee(canvas, marqueeBounds!);
    }
  }

  /// SVGator & Linearity Move signature feature: Draws the on-canvas motion trajectory curve,
  /// sub-frame easing velocity dots, and keyframe pose diamonds (`◆ 0.0s`, `◆ 1.5s`) directly
  /// on the artboard for any selected node with position keyframes.
  void _paintMotionTrajectoryPaths(Canvas canvas, Document sourceDoc) {
    final duration = sourceDoc.duration;
    if (duration <= 0) return;

    final pathPaint = Paint()
      ..color = StudioTheme.accentCyanBright.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final velocityDotPaint = Paint()
      ..color = StudioTheme.accentCyanBright.withValues(alpha: 0.65)
      ..style = PaintingStyle.fill;

    final diamondFill = Paint()
      ..color = StudioTheme.accentAmberBright
      ..style = PaintingStyle.fill;

    final diamondBorder = Paint()
      ..color = StudioTheme.obsidianVoid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    for (final id in selectedNodeIds) {
      final baseNode = sourceDoc.findById(id);
      if (baseNode == null) continue;
      final anim = sourceDoc.animations[id];
      if (anim == null) continue;

      final trackX = anim.tracks[AnimProperty.x];
      final trackY = anim.tracks[AnimProperty.y];
      final hasX = trackX != null && trackX.keyframes.length >= 2;
      final hasY = trackY != null && trackY.keyframes.length >= 2;
      if (!hasX && !hasY) continue;

      final b = baseNode.localBounds;
      if (b.isEmpty) continue;
      final localCenter = b.center;

      final ancestry = sourceDoc.ancestry(id);
      final parentMatrix = concatTransforms(ancestry.take(ancestry.length - 1));
      final baseT = baseNode.transform;

      final keyframeTimes = <double>{
        if (trackX != null) ...trackX.keyframes.map((k) => k.time),
        if (trackY != null) ...trackY.keyframes.map((k) => k.time),
      }.toList()
        ..sort();
      if (keyframeTimes.length < 2) continue;

      final tStart = keyframeTimes.first;
      final tEnd = keyframeTimes.last;
      if (tEnd <= tStart) continue;

      Offset sampleScreenCenterAt(double t) {
        final xVal = trackX?.valueAt(t) ?? baseT.x;
        final yVal = trackY?.valueAt(t) ?? baseT.y;
        final sampledTransform = baseT.copyWith(x: xVal, y: yVal);
        final docPt = (parentMatrix * sampledTransform.toMatrix()).apply(localCenter);
        return _docToScreen(docPt);
      }

      // 1. Sample trajectory path and velocity dots across 32 sub-steps
      const steps = 32;
      final trajectoryPath = Path();
      final velocityDots = <Offset>[];
      for (var i = 0; i <= steps; i++) {
        final t = tStart + (tEnd - tStart) * (i / steps);
        final pt = sampleScreenCenterAt(t);
        if (i == 0) {
          trajectoryPath.moveTo(pt.dx, pt.dy);
        } else {
          trajectoryPath.lineTo(pt.dx, pt.dy);
        }
        if (i % 2 == 1) {
          velocityDots.add(pt);
        }
      }
      canvas.drawPath(trajectoryPath, pathPaint);

      for (final dot in velocityDots) {
        canvas.drawCircle(dot, 2.0, velocityDotPaint);
      }

      // 2. Draw Amber Keyframe Diamonds + Timestamp Labels at each keyframe stop
      for (final kt in keyframeTimes) {
        final pt = sampleScreenCenterAt(kt);
        const r = 5.5;
        final diamond = Path()
          ..moveTo(pt.dx, pt.dy - r)
          ..lineTo(pt.dx + r, pt.dy)
          ..lineTo(pt.dx, pt.dy + r)
          ..lineTo(pt.dx - r, pt.dy)
          ..close();
        canvas.drawPath(diamond, diamondFill);
        canvas.drawPath(diamond, diamondBorder);

        final tp = TextPainter(
          text: TextSpan(
            text: '${kt.toStringAsFixed(1)}s',
            style: const TextStyle(
              color: StudioTheme.accentAmberBright,
              fontSize: 9.5,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w700,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();

        final labelBg = RRect.fromRectAndRadius(
          Rect.fromLTWH(pt.dx + 8, pt.dy - tp.height / 2 - 2, tp.width + 8, tp.height + 4),
          const Radius.circular(3.5),
        );
        canvas.drawRRect(labelBg, Paint()..color = StudioTheme.obsidianSurface);
        canvas.drawRRect(
          labelBg,
          Paint()
            ..color = StudioTheme.obsidianBorderBright
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
        tp.paint(canvas, Offset(pt.dx + 12, pt.dy - tp.height / 2));
      }
    }
  }

  void _paintSmartGuides(Canvas canvas) {
    final guidePaint = Paint()
      ..color = StudioTheme.accentAmber
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;

    for (final g in smartGuides) {
      final p1 = g.isVertical
          ? _docToScreen(Vec2(g.position, g.start))
          : _docToScreen(Vec2(g.start, g.position));
      final p2 = g.isVertical
          ? _docToScreen(Vec2(g.position, g.end))
          : _docToScreen(Vec2(g.end, g.position));

      canvas.drawLine(p1, p2, guidePaint);
    }
  }

  void _paintScreenSpaceSelections(Canvas canvas) {
    final glowPaint = Paint()
      ..color = StudioTheme.accentCyan.withValues(alpha: 0.22)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5;

    final boxPaint = Paint()
      ..color = StudioTheme.accentCyanBright
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.35;

    final handleShadow = Paint()
      ..color = Colors.black.withValues(alpha: 0.45)
      ..style = PaintingStyle.fill;

    final handleFill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final handleBorder = Paint()
      ..color = StudioTheme.accentCyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.75;

    final stemPaint = Paint()
      ..color = StudioTheme.accentCyanBright
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    for (final id in selectedNodeIds) {
      final node = document.findById(id);
      if (node == null) continue;

      final ancestry = document.ancestry(id);
      final fullMatrix = concatTransforms(ancestry);

      if (isNodeEditMode && node is PathNode) {
        _paintPathNodeHandlesScreenSpace(canvas, node, fullMatrix);
        continue;
      }

      final b = node.localBounds;
      if (b.isEmpty) continue;

      final tl = _docToScreen(fullMatrix.apply(Vec2(b.left, b.top)));
      final tr = _docToScreen(fullMatrix.apply(Vec2(b.right, b.top)));
      final br = _docToScreen(fullMatrix.apply(Vec2(b.right, b.bottom)));
      final bl = _docToScreen(fullMatrix.apply(Vec2(b.left, b.bottom)));

      final quadPath = Path()
        ..moveTo(tl.dx, tl.dy)
        ..lineTo(tr.dx, tr.dy)
        ..lineTo(br.dx, br.dy)
        ..lineTo(bl.dx, bl.dy)
        ..close();

      canvas.drawPath(quadPath, glowPaint);
      canvas.drawPath(quadPath, boxPaint);

      // Rotation stem
      final midTop = _docToScreen(fullMatrix.apply(Vec2((b.left + b.right) / 2, b.top)));
      final rotDoc = fullMatrix.apply(
        Vec2((b.left + b.right) / 2, b.top - SelectionTransformHelper.rotationHandleOffset),
      );
      final rotScreen = _docToScreen(rotDoc);
      canvas.drawLine(midTop, rotScreen, stemPaint);

      // Linearity-style circular tactile handles with soft shadow + curved rotation knob
      final handles = SelectionTransformHelper.getHandles(b);
      for (final h in handles) {
        final screenPos = _docToScreen(fullMatrix.apply(h.position));
        if (h.type == HandleType.rotation) {
          canvas.drawCircle(screenPos + const Offset(0, 1.5), 6.8, handleShadow);
          canvas.drawCircle(screenPos, 6.4, handleFill);
          canvas.drawCircle(screenPos, 6.4, handleBorder);
          // Inner curved rotation arc indicator
          canvas.drawArc(
            Rect.fromCircle(center: screenPos, radius: 3.1),
            -math.pi * 0.75,
            math.pi * 1.35,
            false,
            Paint()
              ..color = StudioTheme.accentCyan
              ..style = PaintingStyle.stroke
              ..strokeWidth = 1.2
              ..strokeCap = StrokeCap.round,
          );
        } else {
          canvas.drawCircle(screenPos + const Offset(0, 1.2), 5.2, handleShadow);
          canvas.drawCircle(screenPos, 4.8, handleFill);
          canvas.drawCircle(screenPos, 4.8, handleBorder);
        }
      }

      // Smoked-glass JetBrains Mono dimension badge (`130 × 130` or `130 × 130 • 45°`)
      final midBottom = Offset((bl.dx + br.dx) / 2, math.max(bl.dy, br.dy) + 18);
      final worldW = (b.width * node.transform.scaleX).abs();
      final worldH = (b.height * node.transform.scaleY).abs();
      final rotDeg = node.transform.rotation;
      final dimLabel = rotDeg.abs() > 0.1
          ? '${worldW.toStringAsFixed(0)} × ${worldH.toStringAsFixed(0)}  •  ${rotDeg.toStringAsFixed(0)}°'
          : '${worldW.toStringAsFixed(0)} × ${worldH.toStringAsFixed(0)}';

      final tp = TextPainter(
        text: TextSpan(
          text: dimLabel,
          style: StudioText.monoSmall.copyWith(
            color: StudioTheme.textPrimary,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();

      final badgeRect = RRect.fromRectAndRadius(
        Rect.fromCenter(center: midBottom, width: tp.width + 14, height: tp.height + 7),
        const Radius.circular(6),
      );
      canvas.drawRRect(badgeRect, Paint()..color = const Color(0xEB151720));
      canvas.drawRRect(
        badgeRect,
        Paint()
          ..color = StudioTheme.accentCyanBright.withValues(alpha: 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      tp.paint(canvas, Offset(midBottom.dx - tp.width / 2, midBottom.dy - tp.height / 2));
    }
  }

  void _paintPathNodeHandlesScreenSpace(Canvas canvas, PathNode node, Matrix2D fullMatrix) {
    final tangentPaint = Paint()
      ..color = StudioTheme.accentCyanBright.withValues(alpha: 0.75)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final anchorFill = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final anchorBorder = Paint()
      ..color = StudioTheme.accentCyan
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final controlFill = Paint()
      ..color = StudioTheme.accentAmber
      ..style = PaintingStyle.fill;
    final controlBorder = Paint()
      ..color = StudioTheme.obsidianVoid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    // 1. Draw tangent arms connecting anchor vertices to their cubic/quadratic control handles
    final tangents = PathNodeEditHelper.getControlTangents(node.path);
    for (final (anchor, control) in tangents) {
      final p1 = _docToScreen(fullMatrix.apply(anchor));
      final p2 = _docToScreen(fullMatrix.apply(control));
      canvas.drawLine(p1, p2, tangentPaint);
    }

    // 2. Draw square anchor vertices and circular amber control points
    final handles = PathNodeEditHelper.getHandles(node.path);
    for (final h in handles) {
      final pos = _docToScreen(fullMatrix.apply(h.position));
      if (h.pointType == PointType.anchor) {
        final rect = RRect.fromRectAndRadius(
          Rect.fromCenter(center: pos, width: 7.5, height: 7.5),
          const Radius.circular(1.5),
        );
        canvas.drawRRect(rect, anchorFill);
        canvas.drawRRect(rect, anchorBorder);
      } else {
        canvas.drawCircle(pos, 4.2, controlFill);
        canvas.drawCircle(pos, 4.2, controlBorder);
      }
    }
  }

  void _paintMarquee(Canvas canvas, Bounds bounds) {
    final p1 = _docToScreen(Vec2(bounds.left, bounds.top));
    final p2 = _docToScreen(Vec2(bounds.right, bounds.bottom));
    final rect = Rect.fromPoints(p1, p2);

    canvas.drawRect(
      rect,
      Paint()
        ..color = StudioTheme.accentCyan.withValues(alpha: 0.12)
        ..style = PaintingStyle.fill,
    );
    canvas.drawRect(
      rect,
      Paint()
        ..color = StudioTheme.accentCyanBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );
  }

  @override
  bool shouldRepaint(covariant SelectionOverlayPainter oldDelegate) {
    if (selectedNodeIds.isEmpty &&
        oldDelegate.selectedNodeIds.isEmpty &&
        smartGuides.isEmpty &&
        oldDelegate.smartGuides.isEmpty &&
        marqueeBounds == null &&
        oldDelegate.marqueeBounds == null) {
      return false;
    }
    return oldDelegate.document != document ||
        oldDelegate.baseDocument != baseDocument ||
        oldDelegate.showMotionPaths != showMotionPaths ||
        oldDelegate.selectedNodeIds != selectedNodeIds ||
        oldDelegate.isNodeEditMode != isNodeEditMode ||
        oldDelegate.viewportOffset != viewportOffset ||
        oldDelegate.viewportScale != viewportScale ||
        oldDelegate.smartGuides != smartGuides ||
        oldDelegate.marqueeBounds != marqueeBounds;
  }
}

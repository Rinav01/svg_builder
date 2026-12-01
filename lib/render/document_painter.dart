import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../core/core.dart';
import '../ui/transform_handles.dart';
import 'render_adapters.dart';

/// Paints a [Document] onto a Flutter Canvas along with precision artboard grid,
/// center-axis crosshairs, stage label, and optional onion-skin ghost frames.
class DocumentPainter extends CustomPainter {
  DocumentPainter({
    required this.document,
    this.selectedNodeIds = const {},
    this.isNodeEditMode = false,
    this.peerPresences = const [],
    this.clipToArtboard = false,
    this.showArtboardFrame = true,
    this.showGrid = false,
    this.documentTitle = '',
    this.drawSelectionHandles = true,
    this.outlineViewMode = false,
    this.onionPrevDocument,
    this.onionNextDocument,
  });

  final Document document;
  final Set<String> selectedNodeIds;
  final bool isNodeEditMode;
  final List<PeerPresence> peerPresences;
  final bool clipToArtboard;
  final bool showArtboardFrame;
  final bool showGrid;
  final String documentTitle;
  final bool drawSelectionHandles;
  final bool outlineViewMode;
  final Document? onionPrevDocument;
  final Document? onionNextDocument;

  @override
  void paint(Canvas canvas, Size size) {
    final artboardRect = Rect.fromLTWH(0, 0, document.width, document.height);

    if (showArtboardFrame) {
      // Artboard drop shadow
      canvas.drawShadow(
        Path()..addRect(artboardRect),
        Colors.black.withValues(alpha: 0.55),
        14.0,
        true,
      );

      // Artboard background fill
      final bgColor = document.background?.toUiColor() ?? Colors.white;
      canvas.drawRect(artboardRect, Paint()..color = bgColor);

      // Subtle precision grid inside artboard
      if (showGrid) {
        _paintArtboardGrid(canvas, artboardRect, bgColor);
      }

      // Crisp artboard boundary rim
      canvas.drawRect(
        artboardRect,
        Paint()
          ..color = const Color(0xFF282C38)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );

      // Linearity/Figma-style Artboard Stage Pill above top-left corner
      final stageLabel = documentTitle.isNotEmpty
          ? '$documentTitle  •  ${document.width.toInt()} × ${document.height.toInt()}'
          : '${document.width.toInt()} × ${document.height.toInt()}';
      final tp = TextPainter(
        text: TextSpan(
          text: stageLabel,
          style: const TextStyle(
            fontFamily: 'JetBrainsMono',
            color: Color(0xFF8C8FA1),
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(2, -tp.height - 8));
    } else if (document.background != null) {
      canvas.drawRect(
        artboardRect,
        Paint()..color = document.background!.toUiColor(),
      );
    }

    if (clipToArtboard) {
      canvas.save();
      canvas.clipRect(artboardRect);
    }

    // Onion skinning: previous frame (warm coral-rose tint) & next frame (electric indigo tint)
    if (onionPrevDocument != null) {
      canvas.saveLayer(
        artboardRect,
        Paint()
          ..color = const Color.fromRGBO(255, 255, 255, 0.22)
          ..colorFilter = const ColorFilter.mode(Color(0xAAF43F5E), BlendMode.modulate),
      );
      for (final layer in onionPrevDocument!.layers) {
        _paintNode(canvas, layer);
      }
      canvas.restore();
    }

    if (onionNextDocument != null) {
      canvas.saveLayer(
        artboardRect,
        Paint()
          ..color = const Color.fromRGBO(255, 255, 255, 0.22)
          ..colorFilter = const ColorFilter.mode(Color(0xAA6366F1), BlendMode.modulate),
      );
      for (final layer in onionNextDocument!.layers) {
        _paintNode(canvas, layer);
      }
      canvas.restore();
    }

    for (final layer in document.layers) {
      _paintNode(canvas, layer);
    }

    if (clipToArtboard) {
      canvas.restore();
    }

    if (drawSelectionHandles && selectedNodeIds.isNotEmpty) {
      _paintSelections(canvas);
    }

    if (peerPresences.isNotEmpty) {
      _paintPeerPresences(canvas);
    }
  }

  void _paintArtboardGrid(Canvas canvas, Rect rect, Color bgColor) {
    final isLight = bgColor.computeLuminance() > 0.5;
    final minorPaint = Paint()
      ..color = isLight ? const Color(0x0A000000) : const Color(0x0BFFFFFF)
      ..strokeWidth = 0.75;
    final majorPaint = Paint()
      ..color = isLight ? const Color(0x18000000) : const Color(0x1AFFFFFF)
      ..strokeWidth = 1.0;

    const minorStep = 16.0;
    const majorStep = 64.0;
    for (double x = minorStep; x < rect.width; x += minorStep) {
      final isMajor = (x % majorStep).abs() < 1e-3;
      canvas.drawLine(Offset(x, 0), Offset(x, rect.height), isMajor ? majorPaint : minorPaint);
    }
    for (double y = minorStep; y < rect.height; y += minorStep) {
      final isMajor = (y % majorStep).abs() < 1e-3;
      canvas.drawLine(Offset(0, y), Offset(rect.width, y), isMajor ? majorPaint : minorPaint);
    }

    // Subtle Center-Axis Crosshairs in muted Electric Indigo
    final centerPaint = Paint()
      ..color = const Color(0x2E818CF8)
      ..strokeWidth = 1.0;
    final cx = rect.width / 2;
    final cy = rect.height / 2;
    canvas.drawLine(Offset(cx, 0), Offset(cx, rect.height), centerPaint);
    canvas.drawLine(Offset(0, cy), Offset(rect.width, cy), centerPaint);
  }

  void _paintNode(Canvas canvas, Node node, [double parentOpacity = 1.0]) {
    if (!node.visible) return;
    final effectiveOpacity = (parentOpacity * node.opacity).clamp(0.0, 1.0);
    if (effectiveOpacity <= 0.001) return;

    canvas.save();

    final matrix = node.transform.toMatrix();
    if (!matrix.isIdentity) {
      canvas.transform(matrix.toMatrix4());
    }

    switch (node) {
      case GroupNode():
        for (final child in node.children) {
          _paintNode(canvas, child, effectiveOpacity);
        }
      case ShapeNode():
        final uiPath = node.toPath().toUiPath();
        if (node.style.fillRule == FillRule.evenOdd) {
          uiPath.fillType = ui.PathFillType.evenOdd;
        }

        if (outlineViewMode) {
          final isSel = selectedNodeIds.contains(node.id);
          final wirePaint = Paint()
            ..color = (isSel ? const Color(0xFFFB7185) : const Color(0xFF818CF8))
                .withValues(alpha: (0.88 * effectiveOpacity).clamp(0.15, 1.0))
            ..style = PaintingStyle.stroke
            ..strokeWidth = isSel ? 1.5 : 1.0;
          canvas.drawPath(uiPath, wirePaint);
        } else {
          final fillPaint = node.style.toFillPaint(opacity: effectiveOpacity);
          if (fillPaint != null) {
            canvas.drawPath(uiPath, fillPaint);
          }

          final strokePaint = node.style.toStrokePaint(opacity: effectiveOpacity);
          if (strokePaint != null) {
            canvas.drawPath(uiPath, strokePaint);
          }
        }
      case TextNode():
        final baseTextColor = node.fill?.toUiColor() ?? Colors.black;
        final textColor = effectiveOpacity >= 0.999
            ? baseTextColor
            : baseTextColor.withValues(alpha: (baseTextColor.a * effectiveOpacity).clamp(0.0, 1.0));
        final textPainter = TextPainter(
          text: TextSpan(
            text: node.text,
            style: TextStyle(
              fontSize: node.fontSize,
              fontFamily: node.fontFamily,
              color: textColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        textPainter.paint(canvas, Offset(node.x, node.y));
    }

    canvas.restore();
  }

  void _paintSelections(Canvas canvas) {
    final selPaint = Paint()
      ..color = Colors.blueAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final handlePaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;

    final handleStroke = Paint()
      ..color = Colors.blueAccent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final rotHandlePaint = Paint()
      ..color = Colors.amberAccent
      ..style = PaintingStyle.fill;

    final dashedLinePaint = Paint()
      ..color = Colors.blueAccent.withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    for (final id in selectedNodeIds) {
      final node = document.findById(id);
      if (node == null) continue;

      final ancestry = document.ancestry(id);
      final fullMatrix = concatTransforms(ancestry);

      if (isNodeEditMode && node is PathNode) {
        _paintPathNodeHandles(canvas, node, fullMatrix);
        continue;
      }

      final b = node.localBounds;
      if (b.isEmpty) continue;

      canvas.save();
      canvas.transform(fullMatrix.toMatrix4());

      final r = Rect.fromLTRB(b.left, b.top, b.right, b.bottom);
      canvas.drawRect(r, selPaint);

      // Line connecting top-center to rotation handle
      final midTop = Offset((b.left + b.right) / 2, b.top);
      final rotPos = Offset(midTop.dx, b.top - SelectionTransformHelper.rotationHandleOffset);
      canvas.drawLine(midTop, rotPos, dashedLinePaint);

      // Draw handles
      final handles = SelectionTransformHelper.getHandles(b);
      for (final h in handles) {
        final pos = Offset(h.position.x, h.position.y);
        if (h.type == HandleType.rotation) {
          canvas.drawCircle(pos, 5.0, rotHandlePaint);
          canvas.drawCircle(pos, 5.0, handleStroke);
        } else {
          canvas.drawRect(
            Rect.fromCenter(center: pos, width: 8.0, height: 8.0),
            handlePaint,
          );
          canvas.drawRect(
            Rect.fromCenter(center: pos, width: 8.0, height: 8.0),
            handleStroke,
          );
        }
      }

      canvas.restore();
    }
  }

  void _paintPathNodeHandles(Canvas canvas, PathNode node, Matrix2D fullMatrix) {
    final tangentPaint = Paint()
      ..color = const Color(0xFF818CF8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.25;

    final anchorPaint = Paint()
      ..color = Colors.white
      ..style = PaintingStyle.fill;
    final anchorStroke = Paint()
      ..color = const Color(0xFF6366F1)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    final controlPaint = Paint()
      ..color = const Color(0xFFF43F5E)
      ..style = PaintingStyle.fill;
    final controlStroke = Paint()
      ..color = const Color(0xFF0B0C0E)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;

    canvas.save();
    canvas.transform(fullMatrix.toMatrix4());

    for (final (anchor, control) in PathNodeEditHelper.getControlTangents(node.path)) {
      canvas.drawLine(Offset(anchor.x, anchor.y), Offset(control.x, control.y), tangentPaint);
    }

    final handles = PathNodeEditHelper.getHandles(node.path);
    for (final h in handles) {
      final pos = Offset(h.position.x, h.position.y);
      if (h.pointType == PointType.anchor) {
        canvas.drawCircle(pos, 5.0, anchorPaint);
        canvas.drawCircle(pos, 5.0, anchorStroke);
      } else {
        canvas.drawCircle(pos, 3.8, controlPaint);
        canvas.drawCircle(pos, 3.8, controlStroke);
      }
    }

    canvas.restore();
  }

  void _paintPeerPresences(Canvas canvas) {
    for (final peer in peerPresences) {
      final peerColor = peer.color.toUiColor();

      // 1. Draw remote peer selection outlines
      for (final id in peer.selectedNodeIds) {
        final node = document.findById(id);
        if (node == null) continue;
        final ancestry = document.ancestry(id);
        final fullMatrix = concatTransforms(ancestry);
        final b = node.localBounds;
        if (b.isEmpty) continue;

        canvas.save();
        canvas.transform(fullMatrix.toMatrix4());
        canvas.drawRect(
          Rect.fromLTRB(b.left, b.top, b.right, b.bottom),
          Paint()
            ..color = peerColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        canvas.restore();
      }

      // 2. Draw remote peer cursor and name tag
      if (peer.cursorPosition != null) {
        final pos = Offset(peer.cursorPosition!.x, peer.cursorPosition!.y);

        // Arrow cursor
        final cursorPath = ui.Path()
          ..moveTo(pos.dx, pos.dy)
          ..lineTo(pos.dx + 12, pos.dy + 12)
          ..lineTo(pos.dx + 4, pos.dy + 13)
          ..lineTo(pos.dx, pos.dy + 18)
          ..close();

        canvas.drawPath(cursorPath, Paint()..color = peerColor);
        canvas.drawPath(
          cursorPath,
          Paint()
            ..color = Colors.white
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );

        // Name tag banner
        final nameSpan = TextSpan(
          text: peer.displayName,
          style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold),
        );
        final tp = TextPainter(text: nameSpan, textDirection: TextDirection.ltr)..layout();

        final tagRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(pos.dx + 12, pos.dy + 14, tp.width + 8, tp.height + 4),
          const Radius.circular(3),
        );
        canvas.drawRRect(tagRect, Paint()..color = peerColor);
        tp.paint(canvas, Offset(pos.dx + 16, pos.dy + 16));
      }
    }
  }

  @override
  bool shouldRepaint(covariant DocumentPainter oldDelegate) {
    return oldDelegate.document != document ||
        (drawSelectionHandles && oldDelegate.selectedNodeIds != selectedNodeIds) ||
        oldDelegate.isNodeEditMode != isNodeEditMode ||
        oldDelegate.peerPresences != peerPresences ||
        oldDelegate.clipToArtboard != clipToArtboard ||
        oldDelegate.showArtboardFrame != showArtboardFrame ||
        oldDelegate.showGrid != showGrid ||
        oldDelegate.documentTitle != documentTitle ||
        oldDelegate.drawSelectionHandles != drawSelectionHandles ||
        oldDelegate.outlineViewMode != outlineViewMode ||
        (outlineViewMode && oldDelegate.selectedNodeIds != selectedNodeIds) ||
        oldDelegate.onionPrevDocument != onionPrevDocument ||
        oldDelegate.onionNextDocument != onionNextDocument;
  }
}

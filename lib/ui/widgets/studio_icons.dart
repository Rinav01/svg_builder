import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Bespoke pure-vector studio glyphs modeled after Linearity Curve & Move.
/// Every icon is drawn on a normalized 24×24 coordinate grid with uniform
/// rounded stroke caps/joins so tools, inspectors, and timelines feel unified.
enum StudioIconType {
  select,
  nodeEdit,
  pen,
  eraser,
  rectangle,
  ellipse,
  star,
  text,
  keyframe,
  onionSkin,
  layers,
  inspector,
  stylus,
  touch,
  exportBolt,
  tourCompass,
  play,
  pause,
  loop,
  flipH,
  flipV,
  toPath,
  simplify,
  rulers,
  grid,
  alignLeft,
  alignCenterH,
  alignRight,
  alignTop,
  alignCenterV,
  alignBottom,
  brandMark,
}

class StudioIcon extends StatelessWidget {
  const StudioIcon(
    this.type, {
    super.key,
    this.size = 18.0,
    this.color,
    this.strokeWidth = 1.65,
  });

  final StudioIconType type;
  final double size;
  final Color? color;
  final double strokeWidth;

  @override
  Widget build(BuildContext context) {
    final resolvedColor = color ?? IconTheme.of(context).color ?? Colors.white;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _StudioIconPainter(
          type: type,
          color: resolvedColor,
          strokeWidth: strokeWidth,
        ),
      ),
    );
  }
}

class _StudioIconPainter extends CustomPainter {
  const _StudioIconPainter({
    required this.type,
    required this.color,
    required this.strokeWidth,
  });

  final StudioIconType type;
  final Color color;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / 24.0;
    canvas.save();
    canvas.scale(scale, size.height / 24.0);

    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth / scale * (size.width / 18.0).clamp(0.85, 1.25)
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    switch (type) {
      case StudioIconType.select:
        final p = Path()
          ..moveTo(5.5, 3.5)
          ..lineTo(5.5, 19.2)
          ..lineTo(10.0, 14.8)
          ..lineTo(16.8, 14.8)
          ..close();
        canvas.drawPath(p, stroke);

      case StudioIconType.nodeEdit:
        // Precision direct-selection cursor + Bezier anchor square
        final p = Path()
          ..moveTo(5.0, 4.0)
          ..lineTo(5.0, 16.5)
          ..lineTo(9.2, 12.8)
          ..lineTo(14.8, 12.8)
          ..close();
        canvas.drawPath(p, stroke);
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(14.5, 14.5, 5.5, 5.5), const Radius.circular(1.4)),
          stroke,
        );
        canvas.drawCircle(const Offset(17.25, 17.25), 1.1, fill);

      case StudioIconType.pen:
        // Bezier fountain pen nib
        final nib = Path()
          ..moveTo(12, 3.2)
          ..lineTo(18.5, 12.2)
          ..lineTo(15.2, 18.8)
          ..lineTo(8.8, 18.8)
          ..lineTo(5.5, 12.2)
          ..close();
        canvas.drawPath(nib, stroke);
        canvas.drawLine(const Offset(12, 3.2), const Offset(12, 11.2), stroke);
        canvas.drawCircle(const Offset(12, 12.6), 1.6, fill);
        canvas.drawLine(const Offset(8.0, 21.0), const Offset(16.0, 21.0), stroke);

      case StudioIconType.eraser:
        final body = Path()
          ..moveTo(14.2, 4.5)
          ..lineTo(20.0, 10.3)
          ..lineTo(11.6, 18.7)
          ..lineTo(6.8, 18.7)
          ..lineTo(4.0, 15.9)
          ..close();
        canvas.drawPath(body, stroke);
        canvas.drawLine(const Offset(10.2, 8.6), const Offset(15.8, 14.2), stroke);
        canvas.drawLine(const Offset(6.5, 19.5), const Offset(19.5, 19.5), stroke);

      case StudioIconType.rectangle:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(4.2, 5.2, 15.6, 13.6), const Radius.circular(3.2)),
          stroke,
        );

      case StudioIconType.ellipse:
        canvas.drawOval(const Rect.fromLTWH(3.8, 5.2, 16.4, 13.6), stroke);

      case StudioIconType.star:
        final p = Path();
        for (var i = 0; i < 10; i++) {
          final r = i.isEven ? 8.6 : 4.0;
          final a = -math.pi / 2 + i * math.pi / 5;
          final x = 12.0 + r * math.cos(a);
          final y = 12.4 + r * math.sin(a);
          if (i == 0) {
            p.moveTo(x, y);
          } else {
            p.lineTo(x, y);
          }
        }
        p.close();
        canvas.drawPath(p, stroke);

      case StudioIconType.text:
        canvas.drawLine(const Offset(5.2, 5.5), const Offset(18.8, 5.5), stroke);
        canvas.drawLine(const Offset(12.0, 5.5), const Offset(12.0, 19.0), stroke);
        canvas.drawLine(const Offset(9.0, 19.0), const Offset(15.0, 19.0), stroke);

      case StudioIconType.keyframe:
        final d = Path()
          ..moveTo(12, 4.0)
          ..lineTo(20.0, 12.0)
          ..lineTo(12, 20.0)
          ..lineTo(4.0, 12.0)
          ..close();
        canvas.drawPath(d, fill);

      case StudioIconType.onionSkin:
        canvas.drawCircle(const Offset(9.2, 12.0), 5.6, stroke..color = color.withValues(alpha: 0.45));
        canvas.drawCircle(const Offset(14.8, 12.0), 5.6, stroke..color = color);

      case StudioIconType.layers:
        final top = Path()
          ..moveTo(12, 4.2)
          ..lineTo(20.2, 8.8)
          ..lineTo(12, 13.4)
          ..lineTo(3.8, 8.8)
          ..close();
        final mid = Path()
          ..moveTo(4.2, 13.0)
          ..lineTo(12, 17.4)
          ..lineTo(19.8, 13.0);
        final bot = Path()
          ..moveTo(4.2, 16.8)
          ..lineTo(12, 21.0)
          ..lineTo(19.8, 16.8);
        canvas.drawPath(top, stroke);
        canvas.drawPath(mid, stroke);
        canvas.drawPath(bot, stroke);

      case StudioIconType.inspector:
        canvas.drawLine(const Offset(4.5, 7.0), const Offset(19.5, 7.0), stroke);
        canvas.drawLine(const Offset(4.5, 12.0), const Offset(19.5, 12.0), stroke);
        canvas.drawLine(const Offset(4.5, 17.0), const Offset(19.5, 17.0), stroke);
        canvas.drawCircle(const Offset(9.0, 7.0), 2.1, fill);
        canvas.drawCircle(const Offset(15.5, 12.0), 2.1, fill);
        canvas.drawCircle(const Offset(10.5, 17.0), 2.1, fill);

      case StudioIconType.stylus:
        final body = Path()
          ..moveTo(16.8, 3.8)
          ..lineTo(20.2, 7.2)
          ..lineTo(8.5, 18.9)
          ..lineTo(4.0, 20.0)
          ..lineTo(5.1, 15.5)
          ..close();
        canvas.drawPath(body, stroke);
        canvas.drawLine(const Offset(14.0, 6.6), const Offset(17.4, 10.0), stroke);

      case StudioIconType.touch:
        canvas.drawCircle(const Offset(12, 9.5), 4.5, stroke..color = color.withValues(alpha: 0.45));
        canvas.drawCircle(const Offset(12, 9.5), 2.0, fill);
        final hand = Path()
          ..moveTo(12, 11.5)
          ..lineTo(12, 19.5)
          ..moveTo(8.5, 15.0)
          ..lineTo(12, 19.5)
          ..lineTo(15.5, 15.0);
        canvas.drawPath(hand, stroke..color = color);

      case StudioIconType.exportBolt:
        final bolt = Path()
          ..moveTo(13.2, 3.2)
          ..lineTo(6.2, 13.0)
          ..lineTo(11.8, 13.0)
          ..lineTo(10.8, 20.8)
          ..lineTo(17.8, 11.0)
          ..lineTo(12.2, 11.0)
          ..close();
        canvas.drawPath(bolt, fill);

      case StudioIconType.tourCompass:
        canvas.drawCircle(const Offset(12, 12), 8.2, stroke);
        final needle = Path()
          ..moveTo(15.4, 8.6)
          ..lineTo(13.2, 13.2)
          ..lineTo(8.6, 15.4)
          ..lineTo(10.8, 10.8)
          ..close();
        canvas.drawPath(needle, fill);

      case StudioIconType.play:
        final p = Path()
          ..moveTo(7.5, 5.2)
          ..lineTo(19.0, 12.0)
          ..lineTo(7.5, 18.8)
          ..close();
        canvas.drawPath(p, fill);

      case StudioIconType.pause:
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(6.5, 5.2, 3.8, 13.6), const Radius.circular(1.4)),
          fill,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(const Rect.fromLTWH(13.7, 5.2, 3.8, 13.6), const Radius.circular(1.4)),
          fill,
        );

      case StudioIconType.loop:
        final p1 = Path()
          ..moveTo(17.0, 5.0)
          ..lineTo(19.5, 7.5)
          ..lineTo(17.0, 10.0)
          ..moveTo(4.5, 11.5)
          ..lineTo(4.5, 9.5)
          ..quadraticBezierTo(4.5, 7.5, 6.5, 7.5)
          ..lineTo(19.5, 7.5);
        final p2 = Path()
          ..moveTo(7.0, 19.0)
          ..lineTo(4.5, 16.5)
          ..lineTo(7.0, 14.0)
          ..moveTo(19.5, 12.5)
          ..lineTo(19.5, 14.5)
          ..quadraticBezierTo(19.5, 16.5, 17.5, 16.5)
          ..lineTo(4.5, 16.5);
        canvas.drawPath(p1, stroke);
        canvas.drawPath(p2, stroke);

      case StudioIconType.flipH:
        canvas.drawLine(const Offset(12, 4), const Offset(12, 20), stroke..color = color.withValues(alpha: 0.45));
        final left = Path()
          ..moveTo(9.0, 7.0)
          ..lineTo(4.5, 17.0)
          ..lineTo(9.0, 17.0)
          ..close();
        final right = Path()
          ..moveTo(15.0, 7.0)
          ..lineTo(19.5, 17.0)
          ..lineTo(15.0, 17.0)
          ..close();
        canvas.drawPath(left, stroke..color = color);
        canvas.drawPath(right, fill);

      case StudioIconType.flipV:
        canvas.drawLine(const Offset(4, 12), const Offset(20, 12), stroke..color = color.withValues(alpha: 0.45));
        final top = Path()
          ..moveTo(7.0, 9.0)
          ..lineTo(17.0, 4.5)
          ..lineTo(17.0, 9.0)
          ..close();
        final bot = Path()
          ..moveTo(7.0, 15.0)
          ..lineTo(17.0, 19.5)
          ..lineTo(17.0, 15.0)
          ..close();
        canvas.drawPath(top, stroke..color = color);
        canvas.drawPath(bot, fill);

      case StudioIconType.toPath:
        final curve = Path()
          ..moveTo(5.0, 18.0)
          ..cubicTo(5.0, 7.0, 19.0, 17.0, 19.0, 6.0);
        canvas.drawPath(curve, stroke);
        canvas.drawCircle(const Offset(5.0, 18.0), 2.3, fill);
        canvas.drawCircle(const Offset(19.0, 6.0), 2.3, fill);

      case StudioIconType.simplify:
        final smooth = Path()
          ..moveTo(4.0, 16.5)
          ..quadraticBezierTo(12.0, 4.5, 20.0, 16.5);
        canvas.drawPath(smooth, stroke);
        canvas.drawCircle(const Offset(12.0, 10.5), 2.2, fill);

      case StudioIconType.rulers:
        final l = Path()
          ..moveTo(4.5, 4.5)
          ..lineTo(19.5, 4.5)
          ..lineTo(19.5, 9.0)
          ..lineTo(9.0, 9.0)
          ..lineTo(9.0, 19.5)
          ..lineTo(4.5, 19.5)
          ..close();
        canvas.drawPath(l, stroke);
        canvas.drawLine(const Offset(13.0, 4.5), const Offset(13.0, 7.2), stroke);
        canvas.drawLine(const Offset(16.2, 4.5), const Offset(16.2, 6.5), stroke);
        canvas.drawLine(const Offset(4.5, 13.0), const Offset(7.2, 13.0), stroke);
        canvas.drawLine(const Offset(4.5, 16.2), const Offset(6.5, 16.2), stroke);

      case StudioIconType.grid:
        canvas.drawLine(const Offset(9.0, 4.5), const Offset(9.0, 19.5), stroke);
        canvas.drawLine(const Offset(15.0, 4.5), const Offset(15.0, 19.5), stroke);
        canvas.drawLine(const Offset(4.5, 9.0), const Offset(19.5, 9.0), stroke);
        canvas.drawLine(const Offset(4.5, 15.0), const Offset(19.5, 15.0), stroke);

      case StudioIconType.alignLeft:
        canvas.drawLine(const Offset(5.0, 4.5), const Offset(5.0, 19.5), stroke);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(8.0, 6.8, 11.0, 4.0), const Radius.circular(1.2)), fill);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(8.0, 13.2, 7.0, 4.0), const Radius.circular(1.2)), fill);

      case StudioIconType.alignCenterH:
        canvas.drawLine(const Offset(12.0, 4.5), const Offset(12.0, 19.5), stroke);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(5.5, 6.8, 13.0, 4.0), const Radius.circular(1.2)), fill);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(8.0, 13.2, 8.0, 4.0), const Radius.circular(1.2)), fill);

      case StudioIconType.alignRight:
        canvas.drawLine(const Offset(19.0, 4.5), const Offset(19.0, 19.5), stroke);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(5.0, 6.8, 11.0, 4.0), const Radius.circular(1.2)), fill);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(9.0, 13.2, 7.0, 4.0), const Radius.circular(1.2)), fill);

      case StudioIconType.alignTop:
        canvas.drawLine(const Offset(4.5, 5.0), const Offset(19.5, 5.0), stroke);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(6.8, 8.0, 4.0, 11.0), const Radius.circular(1.2)), fill);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(13.2, 8.0, 4.0, 7.0), const Radius.circular(1.2)), fill);

      case StudioIconType.alignCenterV:
        canvas.drawLine(const Offset(4.5, 12.0), const Offset(19.5, 12.0), stroke);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(6.8, 5.5, 4.0, 13.0), const Radius.circular(1.2)), fill);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(13.2, 8.0, 4.0, 8.0), const Radius.circular(1.2)), fill);

      case StudioIconType.alignBottom:
        canvas.drawLine(const Offset(4.5, 19.0), const Offset(19.5, 19.0), stroke);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(6.8, 5.0, 4.0, 11.0), const Radius.circular(1.2)), fill);
        canvas.drawRRect(RRect.fromRectAndRadius(const Rect.fromLTWH(13.2, 9.0, 4.0, 7.0), const Radius.circular(1.2)), fill);

      case StudioIconType.brandMark:
        // Signature SVG Builder Bezier arc + nib diamond
        final arc = Path()
          ..moveTo(4.5, 17.5)
          ..cubicTo(4.5, 7.5, 19.5, 7.5, 19.5, 17.5);
        canvas.drawPath(arc, stroke);
        final diamond = Path()
          ..moveTo(12.0, 4.5)
          ..lineTo(15.6, 10.5)
          ..lineTo(12.0, 18.5)
          ..lineTo(8.4, 10.5)
          ..close();
        canvas.drawPath(diamond, fill);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _StudioIconPainter old) =>
      old.type != type || old.color != color || old.strokeWidth != strokeWidth;
}

import 'package:flutter/material.dart' hide Easing;
import '../core/core.dart' hide StrokeCap, StrokeJoin;
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_icons.dart';

/// Direct-manipulation Cubic Bezier Easing Curve Studio Modal.
/// Supports dragging P1 (coral-rose) and P2 (electric indigo) handles directly
/// on the 2D curve graph with S Pen or touch, plus 1-tap studio presets.
class EasingPickerDialog extends StatefulWidget {
  const EasingPickerDialog({
    super.key,
    required this.initialEasing,
  });

  final Easing initialEasing;

  static Future<Easing?> show(
    BuildContext context, {
    required Easing initialEasing,
  }) {
    return showDialog<Easing>(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) => EasingPickerDialog(initialEasing: initialEasing),
    );
  }

  @override
  State<EasingPickerDialog> createState() => _EasingPickerDialogState();
}

class _EasingPickerDialogState extends State<EasingPickerDialog> {
  late double _x1;
  late double _y1;
  late double _x2;
  late double _y2;
  late bool _hold;
  String _selectedPreset = 'custom';
  int? _draggingHandle; // 1 for P1, 2 for P2

  static const Easing _bouncePreset = Easing.cubic(0.34, 1.56, 0.64, 1.0);

  @override
  void initState() {
    super.initState();
    _x1 = widget.initialEasing.x1;
    _y1 = widget.initialEasing.y1;
    _x2 = widget.initialEasing.x2;
    _y2 = widget.initialEasing.y2;
    _hold = widget.initialEasing.hold;
    _detectPreset();
  }

  void _detectPreset() {
    if (_hold) {
      _selectedPreset = 'step';
      return;
    }
    if ((_x1 - _bouncePreset.x1).abs() < 1e-3 &&
        (_y1 - _bouncePreset.y1).abs() < 1e-3 &&
        (_x2 - _bouncePreset.x2).abs() < 1e-3 &&
        (_y2 - _bouncePreset.y2).abs() < 1e-3) {
      _selectedPreset = 'bounce';
      return;
    }
    for (final entry in Easing.named.entries) {
      final e = entry.value;
      if (!e.hold &&
          (e.x1 - _x1).abs() < 1e-3 &&
          (e.y1 - _y1).abs() < 1e-3 &&
          (e.x2 - _x2).abs() < 1e-3 &&
          (e.y2 - _y2).abs() < 1e-3) {
        _selectedPreset = entry.key;
        return;
      }
    }
    _selectedPreset = 'custom';
  }

  void _applyPreset(String key) {
    setState(() {
      _selectedPreset = key;
      if (key == 'step') {
        _hold = true;
      } else if (key == 'bounce') {
        _hold = false;
        _x1 = _bouncePreset.x1;
        _y1 = _bouncePreset.y1;
        _x2 = _bouncePreset.x2;
        _y2 = _bouncePreset.y2;
      } else {
        _hold = false;
        final preset = Easing.named[key] ?? Easing.linear;
        _x1 = preset.x1;
        _y1 = preset.y1;
        _x2 = preset.x2;
        _y2 = preset.y2;
      }
    });
  }

  Easing get _currentEasing {
    if (_hold) return Easing.step;
    return Easing.cubic(_x1, _y1, _x2, _y2);
  }

  void _handleGraphPanStart(Offset pos, Size size) {
    if (_hold) return;
    const pad = 28.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    final p1 = Offset(pad + _x1 * w, pad + h - _y1 * h);
    final p2 = Offset(pad + _x2 * w, pad + h - _y2 * h);
    final d1 = (pos - p1).distance;
    final d2 = (pos - p2).distance;
    if (d1 < 28 || d2 < 28) {
      _draggingHandle = d1 <= d2 ? 1 : 2;
    } else {
      _draggingHandle = d1 <= d2 ? 1 : 2;
    }
    _handleGraphPanUpdate(pos, size);
  }

  void _handleGraphPanUpdate(Offset pos, Size size) {
    if (_hold || _draggingHandle == null) return;
    const pad = 28.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;
    final nx = ((pos.dx - pad) / w).clamp(0.0, 1.0);
    final ny = ((pad + h - pos.dy) / h).clamp(-0.5, 1.5);
    setState(() {
      if (_draggingHandle == 1) {
        _x1 = nx;
        _y1 = ny;
      } else {
        _x2 = nx;
        _y2 = ny;
      }
      _selectedPreset = 'custom';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassPod(
        width: 440,
        borderRadius: StudioRadius.island,
        padding: const EdgeInsets.all(StudioSpace.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Row(
              children: [
                const StudioIcon(
                  StudioIconType.toPath,
                  color: StudioTheme.accentCyanBright,
                  size: 18,
                ),
                const SizedBox(width: 10),
                const Text('Easing Curve Studio', style: StudioText.screenTitle),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close_rounded, color: StudioTheme.textMuted, size: 18),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
            const SizedBox(height: StudioSpace.md),

            // Interactive Direct-Drag 2D Bezier Curve Canvas
            LayoutBuilder(
              builder: (context, constraints) {
                const graphH = 196.0;
                final graphSize = Size(constraints.maxWidth, graphH);
                return GestureDetector(
                  onPanStart: (d) => _handleGraphPanStart(d.localPosition, graphSize),
                  onPanUpdate: (d) => _handleGraphPanUpdate(d.localPosition, graphSize),
                  onPanEnd: (_) => _draggingHandle = null,
                  child: Container(
                    height: graphH,
                    decoration: BoxDecoration(
                      color: StudioTheme.glassRecessedFill,
                      borderRadius: BorderRadius.circular(StudioRadius.card),
                      border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                    ),
                    child: CustomPaint(
                      painter: _CurvePreviewPainter(
                        x1: _x1,
                        y1: _y1,
                        x2: _x2,
                        y2: _y2,
                        hold: _hold,
                      ),
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 10),

            // CSS Cubic-Bezier Monospace Pill
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: StudioTheme.glassRecessedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.pill),
                ),
                child: Text(
                  _currentEasing.toCss(),
                  style: StudioText.monoReadout.copyWith(color: StudioTheme.accentCyanBright),
                ),
              ),
            ),
            const SizedBox(height: StudioSpace.md),

            // Preset Pills Wrap
            Wrap(
              spacing: 6,
              runSpacing: 6,
              alignment: WrapAlignment.center,
              children: [
                _presetChip('Linear', 'linear'),
                _presetChip('Ease', 'ease'),
                _presetChip('Ease In', 'ease-in'),
                _presetChip('Ease Out', 'ease-out'),
                _presetChip('Ease In-Out', 'ease-in-out'),
                _presetChip('Bounce', 'bounce'),
                _presetChip('Hold', 'step'),
              ],
            ),

            const SizedBox(height: StudioSpace.lg),
            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Cancel',
                    style: StudioText.label.copyWith(color: StudioTheme.textSecondary),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: StudioTheme.accentAmber,
                    foregroundColor: StudioTheme.obsidianVoid,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(StudioRadius.control),
                    ),
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  ),
                  onPressed: () => Navigator.pop(context, _currentEasing),
                  child: Text(
                    'Apply Curve',
                    style: StudioText.label.copyWith(
                      color: StudioTheme.obsidianVoid,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _presetChip(String label, String key) {
    final isSelected = _selectedPreset == key;
    return InkWell(
      onTap: () => _applyPreset(key),
      borderRadius: BorderRadius.circular(StudioRadius.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 120),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? StudioTheme.accentCyan : StudioTheme.glassElevatedFill,
          borderRadius: BorderRadius.circular(StudioRadius.pill),
          border: Border.all(
            color: isSelected ? StudioTheme.accentCyanBright : StudioTheme.glassRimSubtle,
            width: 0.8,
          ),
        ),
        child: Text(
          label,
          style: StudioText.caption.copyWith(
            color: isSelected ? StudioTheme.textPrimary : StudioTheme.textSecondary,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _CurvePreviewPainter extends CustomPainter {
  const _CurvePreviewPainter({
    required this.x1,
    required this.y1,
    required this.x2,
    required this.y2,
    required this.hold,
  });

  final double x1, y1, x2, y2;
  final bool hold;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 28.0;
    final w = size.width - pad * 2;
    final h = size.height - pad * 2;

    final gridPaint = Paint()
      ..color = Colors.white10
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromLTWH(pad, pad, w, h), const Radius.circular(6)),
      gridPaint,
    );
    canvas.drawLine(Offset(pad, pad + h / 2), Offset(pad + w, pad + h / 2), gridPaint);
    canvas.drawLine(Offset(pad + w / 2, pad), Offset(pad + w / 2, pad + h), gridPaint);

    // Diagonal linear reference
    canvas.drawLine(
      Offset(pad, pad + h),
      Offset(pad + w, pad),
      Paint()
        ..color = Colors.white.withValues(alpha: 0.07)
        ..strokeWidth = 1,
    );

    Offset toPixel(double x, double y) => Offset(pad + x * w, pad + h - y * h);

    if (hold) {
      final stepPath = Path()
        ..moveTo(pad, pad + h)
        ..lineTo(pad + w, pad + h)
        ..lineTo(pad + w, pad);
      canvas.drawPath(
        stepPath,
        Paint()
          ..color = StudioTheme.accentAmberBright
          ..strokeWidth = 2.6
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..style = PaintingStyle.stroke,
      );
      return;
    }

    final p0 = toPixel(0, 0);
    final p1 = toPixel(x1, y1);
    final p2 = toPixel(x2, y2);
    final p3 = toPixel(1, 1);

    // Tangent lines
    final guidePaint = Paint()
      ..color = StudioTheme.accentCyanBright.withValues(alpha: 0.45)
      ..strokeWidth = 1.4;
    canvas.drawLine(p0, p1, guidePaint);
    canvas.drawLine(p3, p2, guidePaint);

    // Cubic bezier curve with subtle indigo halo
    final curvePath = Path()
      ..moveTo(p0.dx, p0.dy)
      ..cubicTo(p1.dx, p1.dy, p2.dx, p2.dy, p3.dx, p3.dy);

    canvas.drawPath(
      curvePath,
      Paint()
        ..color = StudioTheme.accentCyan.withValues(alpha: 0.25)
        ..strokeWidth = 6.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );
    canvas.drawPath(
      curvePath,
      Paint()
        ..color = StudioTheme.accentCyanBright
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke,
    );

    // Start & End Anchor Dots
    canvas.drawCircle(p0, 4.0, Paint()..color = StudioTheme.textPrimary);
    canvas.drawCircle(p3, 4.0, Paint()..color = StudioTheme.textPrimary);

    // Tactile Draggable Control Handles (P1 Coral-Rose, P2 Electric Indigo)
    canvas.drawCircle(p1, 7.5, Paint()..color = StudioTheme.accentAmber);
    canvas.drawCircle(
      p1,
      7.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(p2, 7.5, Paint()..color = StudioTheme.accentCyan);
    canvas.drawCircle(
      p2,
      7.5,
      Paint()
        ..color = Colors.white
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0,
    );
  }

  @override
  bool shouldRepaint(covariant _CurvePreviewPainter old) =>
      old.x1 != x1 || old.y1 != y1 || old.x2 != x2 || old.y2 != y2 || old.hold != hold;
}

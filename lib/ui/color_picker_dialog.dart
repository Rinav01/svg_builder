import 'package:flutter/material.dart';
import '../core/core.dart';
import '../render/render_adapters.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';

/// Premium Linearity-style Color Studio Modal featuring an interactive 2D
/// Saturation × Brightness canvas square, rounded Hue & Alpha spectrum bars,
/// JetBrains Mono hex input, and curated Studio + Document swatches.
class ColorPickerDialog extends StatefulWidget {
  const ColorPickerDialog({
    super.key,
    required this.initialColor,
    this.title = 'Color Studio',
    this.documentColors = const [],
  });

  final RgbaColor initialColor;
  final String title;
  final List<RgbaColor> documentColors;

  static Future<RgbaColor?> show(
    BuildContext context, {
    required RgbaColor initialColor,
    String title = 'Color Studio',
    List<RgbaColor> documentColors = const [],
  }) {
    return showDialog<RgbaColor>(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) => ColorPickerDialog(
        initialColor: initialColor,
        title: title,
        documentColors: documentColors,
      ),
    );
  }

  @override
  State<ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<ColorPickerDialog> {
  late double _hue;
  late double _saturation;
  late double _value;
  late double _alpha;
  late TextEditingController _hexController;

  static const List<RgbaColor> _presetPalette = [
    RgbaColor(0xFFFAFAFA), // Snow
    RgbaColor(0xFF9E9EA9), // Zinc
    RgbaColor(0xFF191B20), // Graphite
    RgbaColor(0xFF6366F1), // Electric Indigo
    RgbaColor(0xFF818CF8), // Periwinkle
    RgbaColor(0xFFF43F5E), // Coral-Rose
    RgbaColor(0xFFFB7185), // Soft Rose
    RgbaColor(0xFF10B981), // Mint Emerald
    RgbaColor(0xFF38BDF8), // Sky
    RgbaColor(0xFFF59E0B), // Warm Amber
    RgbaColor(0xFFA855F7), // Violet
    RgbaColor(0xFFEC4899), // Magenta
  ];

  @override
  void initState() {
    super.initState();
    final hsv = HSVColor.fromColor(widget.initialColor.toUiColor());
    _hue = hsv.hue;
    _saturation = hsv.saturation;
    _value = hsv.value;
    _alpha = hsv.alpha;
    _hexController = TextEditingController(text: _formatHex(widget.initialColor));
  }

  @override
  void dispose() {
    _hexController.dispose();
    super.dispose();
  }

  RgbaColor get _currentColor {
    final uiColor = HSVColor.fromAHSV(_alpha, _hue, _saturation, _value).toColor();
    return RgbaColor(uiColor.toARGB32());
  }

  String _formatHex(RgbaColor color) {
    return '#${color.value.toRadixString(16).padLeft(8, '0').toUpperCase()}';
  }

  void _onColorChanged() {
    setState(() {
      _hexController.text = _formatHex(_currentColor);
    });
  }

  void _applyHex(String input) {
    final clean = input.replaceAll('#', '').trim();
    if (clean.length == 6 || clean.length == 8) {
      final padded = clean.length == 6 ? 'FF$clean' : clean;
      final val = int.tryParse(padded, radix: 16);
      if (val != null) {
        final hsv = HSVColor.fromColor(Color(val));
        setState(() {
          _hue = hsv.hue;
          _saturation = hsv.saturation;
          _value = hsv.value;
          _alpha = hsv.alpha;
        });
      }
    }
  }

  void _selectPreset(RgbaColor color) {
    final hsv = HSVColor.fromColor(color.toUiColor());
    setState(() {
      _hue = hsv.hue;
      _saturation = hsv.saturation;
      _value = hsv.value;
      _alpha = hsv.alpha;
      _hexController.text = _formatHex(color);
    });
  }

  void _updateSvFromOffset(Offset localPos, Size boxSize) {
    _saturation = (localPos.dx / boxSize.width).clamp(0.0, 1.0);
    _value = (1.0 - localPos.dy / boxSize.height).clamp(0.0, 1.0);
    _onColorChanged();
  }

  @override
  Widget build(BuildContext context) {
    final currentColor = _currentColor;
    final currentUiColor = currentColor.toUiColor();
    final pureHueColor = HSVColor.fromAHSV(1.0, _hue, 1.0, 1.0).toColor();

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassPod(
        width: 360,
        borderRadius: StudioRadius.island,
        padding: const EdgeInsets.all(StudioSpace.lg),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Header
              Row(
                children: [
                  Container(
                    width: 24,
                    height: 24,
                    decoration: BoxDecoration(
                      color: currentUiColor,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white30, width: 1.5),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(widget.title, style: StudioText.screenTitle),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, color: StudioTheme.textMuted, size: 18),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: StudioSpace.md),

              // 2D Interactive Saturation × Brightness Square
              LayoutBuilder(
                builder: (context, constraints) {
                  const boxH = 168.0;
                  final boxSize = Size(constraints.maxWidth, boxH);
                  final thumbX = _saturation * boxSize.width;
                  final thumbY = (1.0 - _value) * boxSize.height;

                  return GestureDetector(
                    onPanDown: (d) => _updateSvFromOffset(d.localPosition, boxSize),
                    onPanUpdate: (d) => _updateSvFromOffset(d.localPosition, boxSize),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(StudioRadius.card),
                      child: SizedBox(
                        height: boxH,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            // Base Pure Hue
                            ColoredBox(color: pureHueColor),
                            // Left-to-right White -> Transparent saturation gradient
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [Colors.white, Color(0x00FFFFFF)],
                                ),
                              ),
                            ),
                            // Top-to-bottom Transparent -> Black brightness gradient
                            const DecoratedBox(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [Color(0x00000000), Colors.black],
                                ),
                              ),
                            ),
                            // Tactile Circular Color Loupe Indicator
                            Positioned(
                              left: (thumbX - 10).clamp(0.0, boxSize.width - 20),
                              top: (thumbY - 10).clamp(0.0, boxSize.height - 20),
                              child: Container(
                                width: 20,
                                height: 20,
                                decoration: BoxDecoration(
                                  color: currentUiColor,
                                  shape: BoxShape.circle,
                                  border: Border.all(color: Colors.white, width: 2.5),
                                  boxShadow: const [
                                    BoxShadow(color: Colors.black54, blurRadius: 6),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
              const SizedBox(height: StudioSpace.md),

              // Rounded Hue Spectrum Bar
              _buildSpectrumSlider(
                label: 'Hue',
                valueLabel: '${_hue.round()}°',
                value: _hue,
                min: 0,
                max: 360,
                gradient: const LinearGradient(
                  colors: [
                    Color(0xFFFF0000),
                    Color(0xFFFFFF00),
                    Color(0xFF00FF00),
                    Color(0xFF00FFFF),
                    Color(0xFF0000FF),
                    Color(0xFFFF00FF),
                    Color(0xFFFF0000),
                  ],
                ),
                onChanged: (v) {
                  _hue = v;
                  _onColorChanged();
                },
              ),
              const SizedBox(height: StudioSpace.sm),

              // Rounded Opacity / Alpha Bar
              _buildSpectrumSlider(
                label: 'Opacity',
                valueLabel: '${(_alpha * 100).round()}%',
                value: _alpha,
                min: 0.0,
                max: 1.0,
                gradient: LinearGradient(
                  colors: [
                    pureHueColor.withValues(alpha: 0.0),
                    pureHueColor,
                  ],
                ),
                onChanged: (v) {
                  _alpha = v;
                  _onColorChanged();
                },
              ),
              const SizedBox(height: StudioSpace.md),

              // Hex Code Pill Row
              Container(
                height: StudioSize.inputHeight,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: StudioTheme.glassRecessedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.control),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: Row(
                  children: [
                    Text('HEX', style: StudioText.caption),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _hexController,
                        style: StudioText.monoReadout,
                        textAlign: TextAlign.right,
                        decoration: const InputDecoration(
                          isDense: true,
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.zero,
                        ),
                        onSubmitted: _applyHex,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: StudioSpace.md),

              // Curated Swatches
              Text('Studio Swatches', style: StudioText.sectionHeader),
              const SizedBox(height: StudioSpace.sm),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in _presetPalette)
                    GestureDetector(
                      onTap: () => _selectPreset(c),
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: c.toUiColor(),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: currentColor == c ? Colors.white : Colors.white24,
                            width: currentColor == c ? 2.0 : 1.0,
                          ),
                        ),
                      ),
                    ),
                ],
              ),

              if (widget.documentColors.isNotEmpty) ...[
                const SizedBox(height: StudioSpace.md),
                Text('Document Palette', style: StudioText.sectionHeader),
                const SizedBox(height: StudioSpace.sm),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final c in widget.documentColors.take(12))
                      GestureDetector(
                        onTap: () => _selectPreset(c),
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: c.toUiColor(),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white24),
                          ),
                        ),
                      ),
                  ],
                ),
              ],

              const SizedBox(height: StudioSpace.lg),
              // Actions
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text(
                      'Cancel',
                      style: StudioText.label.copyWith(color: StudioTheme.textSecondary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(_currentColor),
                    style: FilledButton.styleFrom(
                      backgroundColor: StudioTheme.accentAmber,
                      foregroundColor: StudioTheme.obsidianVoid,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(StudioRadius.control),
                      ),
                      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                    ),
                    child: Text(
                      'Apply Color',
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
      ),
    );
  }

  Widget _buildSpectrumSlider({
    required String label,
    required String valueLabel,
    required double value,
    required double min,
    required double max,
    required Gradient gradient,
    required ValueChanged<double> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(label, style: StudioText.caption),
            const Spacer(),
            Text(valueLabel, style: StudioText.monoSmall),
          ],
        ),
        const SizedBox(height: 5),
        Container(
          height: 22,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(11),
            gradient: gradient,
            border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
          ),
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackShape: const RectangularSliderTrackShape(),
              trackHeight: 22,
              activeTrackColor: Colors.transparent,
              inactiveTrackColor: Colors.transparent,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 10, elevation: 3),
              thumbColor: Colors.white,
              overlayShape: SliderComponentShape.noOverlay,
            ),
            child: Slider(
              value: value.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }
}

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import '../core/core.dart';
import '../render/document_painter.dart';
import '../services/compute_isolate_service.dart';
import '../services/file_storage_service.dart';
import 'editor_controller.dart';
import 'theme/studio_theme.dart';

enum ExportStudioFormat {
  lottie,
  svg,
  png,
}

enum ExportStageBackdrop {
  dark,
  light,
  checkerboard,
}

/// Lottielab & Rive-inspired Split-Screen Interactive Export & Handoff Studio Modal.
///
/// Left Pane:
/// - Real-time 60/120Hz interactive animation preview stage with Play/Pause & timeline scrubber.
/// - Backdrop switcher (`Studio Dark`, `Paper Light`, `Transparency Grid`).
/// - Developer telemetry strip (`Payload KB`, `FPS`, `Frames`, `Vector Layers`, `Bodymovin v5.7.8`).
///
/// Right Pane:
/// - Format tabs (`Lottie JSON` | `SVG 1.1 XML` | `Lossless PNG 1x/2x/4x`).
/// - Live monospace code preview with 1-tap `Copy Code`, `Share File`, and `Save to Device`.
class ExportStudioDialog extends StatefulWidget {
  const ExportStudioDialog({
    super.key,
    required this.controller,
  });

  final EditorController controller;

  static Future<void> show(
    BuildContext context, {
    required EditorController controller,
  }) {
    return showDialog<void>(
      context: context,
      builder: (context) => ExportStudioDialog(controller: controller),
    );
  }

  @override
  State<ExportStudioDialog> createState() => _ExportStudioDialogState();
}

class _ExportStudioDialogState extends State<ExportStudioDialog>
    with SingleTickerProviderStateMixin {
  ExportStudioFormat _format = ExportStudioFormat.lottie;
  ExportStageBackdrop _backdrop = ExportStageBackdrop.dark;

  late final Ticker _ticker;
  double _previewTime = 0.0;
  bool _isPlaying = true;
  Duration _lastElapsed = Duration.zero;

  String _compiledLottieJson = '';
  String _compiledSvgXml = '';
  bool _isCompiling = true;

  double _pngScale = 2.0;
  bool _pngTransparent = true;

  Document get _doc => widget.controller.document;

  @override
  void initState() {
    super.initState();
    _previewTime = widget.controller.currentTime;
    _ticker = createTicker(_onTick)..start();
    _compilePayloads();
  }

  void _onTick(Duration elapsed) {
    if (!_isPlaying) {
      _lastElapsed = elapsed;
      return;
    }
    final dt = (elapsed - _lastElapsed).inMicroseconds / 1e6;
    _lastElapsed = elapsed;
    if (dt <= 0 || dt > 0.5) return;

    final dur = _doc.duration;
    if (dur <= 0) return;
    setState(() {
      _previewTime = (_previewTime + dt) % dur;
    });
  }

  Future<void> _compilePayloads() async {
    setState(() => _isCompiling = true);
    try {
      final evalAtCurrent = evaluateAt(_doc, _previewTime);
      final lottieFuture = ComputeIsolateService.exportLottieAsync(_doc);
      final svgFuture = ComputeIsolateService.exportSvgAsync(evalAtCurrent);
      final results = await Future.wait([lottieFuture, svgFuture]);
      if (mounted) {
        setState(() {
          _compiledLottieJson = results[0];
          _compiledSvgXml = results[1];
          _isCompiling = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _compiledLottieJson = LottieExporter.export(_doc);
          _compiledSvgXml = exportSvg(evaluateAt(_doc, _previewTime));
          _isCompiling = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  String get _activeCode =>
      _format == ExportStudioFormat.lottie ? _compiledLottieJson : _compiledSvgXml;

  String get _payloadSizeKb {
    final bytes = utf8.encode(_activeCode).length;
    return '${(bytes / 1024).toStringAsFixed(1)} KB';
  }

  int get _shapeCount {
    var count = 0;
    for (final n in _doc.walk()) {
      if (n is! GroupNode) count++;
    }
    return count;
  }

  Future<void> _copyToClipboard() async {
    await Clipboard.setData(ClipboardData(text: _activeCode));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Copied ${_format == ExportStudioFormat.lottie ? 'Lottie JSON' : 'SVG XML'} ($_payloadSizeKb) to clipboard',
          ),
        ),
      );
    }
  }

  Future<void> _saveToDevice() async {
    final docName = widget.controller.documentName.isNotEmpty
        ? widget.controller.documentName.replaceAll(RegExp(r'[^\w\- ]'), '').trim()
        : 'studio_export';

    try {
      String? savedPath;
      if (_format == ExportStudioFormat.lottie) {
        savedPath = await FileStorageService.exportLottieFile(
          _doc,
          defaultName: '$docName.json',
        );
      } else if (_format == ExportStudioFormat.svg) {
        savedPath = await FileStorageService.exportSvgFile(
          evaluateAt(_doc, _previewTime),
          defaultName: '$docName.svg',
        );
      } else {
        savedPath = await FileStorageService.exportPngFile(
          evaluateAt(_doc, _previewTime),
          defaultName: '${docName}_${_pngScale.toInt()}x.png',
          scale: _pngScale,
          transparent: _pngTransparent,
        );
      }
      if (savedPath != null && mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported to $savedPath')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    }
  }

  Future<void> _shareFile() async {
    final docName = widget.controller.documentName.isNotEmpty
        ? widget.controller.documentName.replaceAll(RegExp(r'[^\w\- ]'), '').trim()
        : 'studio_export';

    try {
      if (_format == ExportStudioFormat.lottie) {
        final bytes = Uint8List.fromList(utf8.encode(_compiledLottieJson));
        await FileStorageService.shareDocumentFile(
          fileName: '$docName.json',
          bytes: bytes,
          mimeType: 'application/json',
          subject: 'Lottie Animation: $docName',
        );
      } else if (_format == ExportStudioFormat.svg) {
        final svgStr = exportSvg(evaluateAt(_doc, _previewTime));
        final bytes = Uint8List.fromList(utf8.encode(svgStr));
        await FileStorageService.shareDocumentFile(
          fileName: '$docName.svg',
          bytes: bytes,
          mimeType: 'image/svg+xml',
          subject: 'SVG Graphic: $docName',
        );
      } else {
        final bytes = await FileStorageService.renderToPng(
          evaluateAt(_doc, _previewTime),
          scale: _pngScale,
          transparent: _pngTransparent,
        );
        await FileStorageService.shareDocumentFile(
          fileName: '${docName}_${_pngScale.toInt()}x.png',
          bytes: bytes,
          mimeType: 'image/png',
          subject: 'PNG Image: $docName',
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Share failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final evaluatedFrame = evaluateAt(_doc, _previewTime);
    final previewDoc = _backdrop == ExportStageBackdrop.checkerboard
        ? evaluatedFrame.copyWith(clearBackground: true)
        : (_backdrop == ExportStageBackdrop.light
            ? evaluatedFrame.copyWith(background: const RgbaColor(0xFFF8FAFC))
            : evaluatedFrame);

    return Dialog(
      backgroundColor: StudioTheme.obsidianSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: StudioTheme.obsidianBorderBright),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 780, maxHeight: 500),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Top Modal Header
            Container(
              height: 46,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              decoration: const BoxDecoration(
                color: StudioTheme.obsidianSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
                border: Border(bottom: BorderSide(color: StudioTheme.obsidianBorder)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(5),
                    decoration: BoxDecoration(
                      color: StudioTheme.accentAmberSurface,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: StudioTheme.accentAmber),
                    ),
                    child: const Icon(Icons.bolt, size: 15, color: StudioTheme.accentAmberBright),
                  ),
                  const SizedBox(width: 10),
                  const Text(
                    'Export & Developer Handoff Studio',
                    style: TextStyle(
                      color: StudioTheme.textPrimary,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                    decoration: BoxDecoration(
                      color: StudioTheme.obsidianVoid,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(color: StudioTheme.obsidianBorder),
                    ),
                    child: Text(
                      '${_doc.width.toInt()}×${_doc.height.toInt()}  •  ${_doc.fps.toInt()} FPS',
                      style: const TextStyle(
                        color: StudioTheme.textSecondary,
                        fontSize: 10.5,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, size: 17, color: StudioTheme.textMuted),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // 2. Split-Screen Body (Left: Live Preview Stage, Right: Format & Code Inspector)
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // LEFT PANE: Live Interactive Preview Stage
                  Expanded(
                    flex: 5,
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: const BoxDecoration(
                        color: StudioTheme.obsidianVoid,
                        border: Border(right: BorderSide(color: StudioTheme.obsidianBorder)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Backdrop Toggle Strip
                          Row(
                            children: [
                              const Text(
                                'Live Preview',
                                style: TextStyle(
                                  color: StudioTheme.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              _backdropChip('Dark', ExportStageBackdrop.dark),
                              const SizedBox(width: 4),
                              _backdropChip('Light', ExportStageBackdrop.light),
                              const SizedBox(width: 4),
                              _backdropChip('Grid', ExportStageBackdrop.checkerboard),
                            ],
                          ),
                          const SizedBox(height: 10),

                          // Live Vector Viewport Stage
                          Expanded(
                            child: Container(
                              decoration: BoxDecoration(
                                color: _backdrop == ExportStageBackdrop.light
                                    ? const Color(0xFFF8FAFC)
                                    : StudioTheme.obsidianSurface,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(color: StudioTheme.obsidianBorderBright),
                              ),
                              clipBehavior: Clip.hardEdge,
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  if (_backdrop == ExportStageBackdrop.checkerboard)
                                    CustomPaint(painter: _CheckerboardPainter()),
                                  FittedBox(
                                    fit: BoxFit.contain,
                                    child: SizedBox(
                                      width: _doc.width,
                                      height: _doc.height,
                                      child: CustomPaint(
                                        painter: DocumentPainter(
                                          document: previewDoc,
                                          showArtboardFrame: false,
                                          drawSelectionHandles: false,
                                          clipToArtboard: true,
                                        ),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),

                          // Scrubber Controls
                          Row(
                            children: [
                              InkWell(
                                onTap: () {
                                  setState(() {
                                    _isPlaying = !_isPlaying;
                                    _lastElapsed = Duration.zero;
                                  });
                                },
                                borderRadius: BorderRadius.circular(5),
                                child: Container(
                                  width: 26,
                                  height: 24,
                                  decoration: BoxDecoration(
                                    color: StudioTheme.accentAmber,
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Icon(
                                    _isPlaying ? Icons.pause : Icons.play_arrow,
                                    size: 15,
                                    color: StudioTheme.obsidianVoid,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: SliderTheme(
                                  data: SliderTheme.of(context).copyWith(
                                    activeTrackColor: StudioTheme.accentCyan,
                                    inactiveTrackColor: StudioTheme.obsidianBorder,
                                    thumbColor: StudioTheme.textPrimary,
                                    trackHeight: 2.5,
                                  ),
                                  child: Slider(
                                    value: _previewTime.clamp(0.0, _doc.duration),
                                    min: 0.0,
                                    max: _doc.duration > 0 ? _doc.duration : 1.0,
                                    onChanged: (v) {
                                      setState(() {
                                        _isPlaying = false;
                                        _previewTime = v;
                                        if (_format == ExportStudioFormat.svg) {
                                          _compiledSvgXml = exportSvg(evaluateAt(_doc, _previewTime));
                                        }
                                      });
                                    },
                                  ),
                                ),
                              ),
                              Text(
                                '${_previewTime.toStringAsFixed(2)}s / ${_doc.duration.toStringAsFixed(1)}s',
                                style: const TextStyle(
                                  color: StudioTheme.textSecondary,
                                  fontSize: 10.5,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),

                          // Developer Telemetry Badges
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              _telemetryBadge('Payload: $_payloadSizeKb', StudioTheme.accentCyanBright),
                              _telemetryBadge('Layers: $_shapeCount', StudioTheme.textSecondary),
                              _telemetryBadge('Frames: ${(_doc.duration * _doc.fps).round()}', StudioTheme.textSecondary),
                              if (_format == ExportStudioFormat.lottie)
                                _telemetryBadge('Bodymovin v5.7.8', StudioTheme.accentAmberBright),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  // RIGHT PANE: Format Tabs, Code Inspector & Actions
                  Expanded(
                    flex: 5,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Format Segmented Selector
                          Container(
                            height: 34,
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: StudioTheme.obsidianVoid,
                              borderRadius: BorderRadius.circular(7),
                              border: Border.all(color: StudioTheme.obsidianBorder),
                            ),
                            child: Row(
                              children: [
                                _formatTab('Lottie JSON', ExportStudioFormat.lottie),
                                _formatTab('Vector SVG', ExportStudioFormat.svg),
                                _formatTab('High-Res PNG', ExportStudioFormat.png),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),

                          // Format-specific body
                          Expanded(
                            child: _format == ExportStudioFormat.png
                                ? _buildPngOptionsBody()
                                : _buildCodeInspectorBody(),
                          ),
                          const SizedBox(height: 12),

                          // Bottom Action Row
                          Row(
                            children: [
                              if (_format != ExportStudioFormat.png) ...[
                                OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: StudioTheme.textPrimary,
                                    side: const BorderSide(color: StudioTheme.obsidianBorderBright),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                  ),
                                  icon: const Icon(Icons.copy, size: 14),
                                  label: const Text('Copy Code', style: TextStyle(fontSize: 12)),
                                  onPressed: _copyToClipboard,
                                ),
                                const SizedBox(width: 8),
                              ],
                              OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: StudioTheme.textPrimary,
                                  side: const BorderSide(color: StudioTheme.obsidianBorderBright),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                                ),
                                icon: const Icon(Icons.ios_share, size: 14),
                                label: const Text('Share', style: TextStyle(fontSize: 12)),
                                onPressed: _shareFile,
                              ),
                              const Spacer(),
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  backgroundColor: StudioTheme.accentAmber,
                                  foregroundColor: StudioTheme.obsidianVoid,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                ),
                                icon: const Icon(Icons.download_rounded, size: 16),
                                label: Text(
                                  _format == ExportStudioFormat.lottie
                                      ? 'Save Lottie (.json)'
                                      : (_format == ExportStudioFormat.svg
                                          ? 'Save SVG (.svg)'
                                          : 'Save PNG (${_pngScale.toInt()}x)'),
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                                ),
                                onPressed: _saveToDevice,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCodeInspectorBody() {
    if (_isCompiling) {
      return const Center(
        child: CircularProgressIndicator(color: StudioTheme.accentCyan),
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianVoid,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: StudioTheme.obsidianBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                _format == ExportStudioFormat.lottie
                    ? 'Compiled Bodymovin Lottie Schema'
                    : 'Standalone SVG 1.1 Vector Markup',
                style: const TextStyle(
                  color: StudioTheme.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Text(
                _payloadSizeKb,
                style: const TextStyle(
                  color: StudioTheme.accentCyanBright,
                  fontSize: 10.5,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Divider(color: StudioTheme.obsidianBorder, height: 1),
          const SizedBox(height: 6),
          Expanded(
            child: SingleChildScrollView(
              child: SelectableText(
                _activeCode,
                style: const TextStyle(
                  color: StudioTheme.textPrimary,
                  fontSize: 11,
                  fontFamily: 'monospace',
                  height: 1.4,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPngOptionsBody() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianVoid,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: StudioTheme.obsidianBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Super-Sampled Resolution Scale',
            style: TextStyle(
              color: StudioTheme.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (final s in [1.0, 2.0, 4.0])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                      onTap: () => setState(() => _pngScale = s),
                      borderRadius: BorderRadius.circular(6),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _pngScale == s
                              ? StudioTheme.accentCyanSurface
                              : StudioTheme.obsidianSurface,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: _pngScale == s
                                ? StudioTheme.accentCyan
                                : StudioTheme.obsidianBorder,
                          ),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${s.toInt()}x Scale',
                              style: TextStyle(
                                color: _pngScale == s
                                    ? StudioTheme.accentCyanBright
                                    : StudioTheme.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${(_doc.width * s).round()}×${(_doc.height * s).round()}',
                              style: const TextStyle(
                                color: StudioTheme.textMuted,
                                fontSize: 10,
                                fontFamily: 'monospace',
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
          const SizedBox(height: 14),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text(
              'Transparent Alpha Background',
              style: TextStyle(color: StudioTheme.textPrimary, fontSize: 12.5),
            ),
            subtitle: const Text(
              'Omit artboard backdrop fill for clean sprite/sticker overlays',
              style: TextStyle(color: StudioTheme.textMuted, fontSize: 11),
            ),
            value: _pngTransparent,
            activeThumbColor: StudioTheme.accentCyanBright,
            onChanged: (val) {
              setState(() {
                _pngTransparent = val;
                if (val) _backdrop = ExportStageBackdrop.checkerboard;
              });
            },
          ),
        ],
      ),
    );
  }

  Widget _formatTab(String label, ExportStudioFormat fmt) {
    final isSelected = _format == fmt;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _format = fmt),
        child: Container(
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isSelected ? StudioTheme.obsidianElevated : Colors.transparent,
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: isSelected ? StudioTheme.textPrimary : StudioTheme.textSecondary,
              fontSize: 11.5,
              fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }

  Widget _backdropChip(String label, ExportStageBackdrop mode) {
    final isSelected = _backdrop == mode;
    return InkWell(
      onTap: () => setState(() => _backdrop = mode),
      borderRadius: BorderRadius.circular(4),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: isSelected ? StudioTheme.obsidianElevated : Colors.transparent,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(
            color: isSelected ? StudioTheme.obsidianBorderBright : StudioTheme.obsidianBorder,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? StudioTheme.textPrimary : StudioTheme.textMuted,
            fontSize: 10,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _telemetryBadge(String text, Color textColor) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianSurface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: StudioTheme.obsidianBorder),
      ),
      child: Text(
        text,
        style: TextStyle(
          color: textColor,
          fontSize: 10,
          fontFamily: 'monospace',
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _CheckerboardPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    const cell = 14.0;
    final darkPaint = Paint()..color = const Color(0xFF14181F);
    final lightPaint = Paint()..color = const Color(0xFF1D232D);

    for (double y = 0; y < size.height; y += cell) {
      for (double x = 0; x < size.width; x += cell) {
        final isEven = ((x / cell).floor() + (y / cell).floor()).isEven;
        canvas.drawRect(
          Rect.fromLTWH(x, y, cell, cell),
          isEven ? darkPaint : lightPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

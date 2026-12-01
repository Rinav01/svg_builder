import 'package:flutter/material.dart';
import '../core/core.dart';
import '../render/render_adapters.dart';
import 'color_picker_dialog.dart';
import 'editor_controller.dart';
import 'theme/studio_theme.dart';
import 'widgets/scrubbable_number_input.dart';
import 'widgets/studio_feedback.dart';
import 'widgets/studio_icons.dart';

/// Clean, Figma/Rive-grade Properties Inspector Panel.
class PropertiesPanel extends StatefulWidget {
  const PropertiesPanel({
    super.key,
    required this.controller,
    required this.onClose,
  });

  final EditorController controller;
  final VoidCallback onClose;

  @override
  State<PropertiesPanel> createState() => _PropertiesPanelState();
}

class _PropertiesPanelState extends State<PropertiesPanel> {
  EditorController get controller => widget.controller;
  double _activeFreehandSize = 8.0;
  final Set<String> _collapsedSections = {};

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final selectedIds = controller.selectedNodeIds;
        final selectedNode = selectedIds.length == 1
            ? controller.renderedDocument.findById(selectedIds.first) ??
                controller.document.findById(selectedIds.first)
            : null;

        return Material(
          color: Colors.transparent,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Quick Visual Alignment Bar when 1 or more objects are selected
              if (selectedIds.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
                  child: _buildAlignmentToolbar(),
                ),

              // Inspector Body (Grouped Bento Section Cards)
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(10, 4, 10, 12),
                  child: selectedNode != null
                      ? _buildNodeInspector(context, selectedNode)
                      : (selectedIds.length > 1
                          ? _buildMultiSelectionInspector(context)
                          : _buildDocumentInspector(context)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAlignmentToolbar() {
    return Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: StudioTheme.glassElevatedFill,
        borderRadius: BorderRadius.circular(StudioRadius.card),
        border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _alignBtn(StudioIconType.alignLeft, 'Align Left', AlignmentTarget.left),
          _alignBtn(StudioIconType.alignCenterH, 'Align Horizontal Center', AlignmentTarget.centerHorizontal),
          _alignBtn(StudioIconType.alignRight, 'Align Right', AlignmentTarget.right),
          Container(width: 1, height: 18, color: StudioTheme.glassRimSubtle),
          _alignBtn(StudioIconType.alignTop, 'Align Top', AlignmentTarget.top),
          _alignBtn(StudioIconType.alignCenterV, 'Align Vertical Center', AlignmentTarget.centerVertical),
          _alignBtn(StudioIconType.alignBottom, 'Align Bottom', AlignmentTarget.bottom),
        ],
      ),
    );
  }

  Widget _alignBtn(StudioIconType icon, String tooltip, AlignmentTarget target) {
    return IconButton(
      icon: StudioIcon(icon, size: 15, color: StudioTheme.textSecondary),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      constraints: const BoxConstraints(minWidth: 34, minHeight: 32),
      onPressed: () {
        StudioHaptics.selection();
        controller.alignSelected(target);
      },
    );
  }

  Widget _bentoCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
    Widget? trailing,
  }) {
    final isCollapsed = _collapsedSections.contains(title);
    return Container(
      margin: const EdgeInsets.only(bottom: StudioSpace.md),
      padding: const EdgeInsets.all(StudioSpace.md),
      decoration: BoxDecoration(
        color: StudioTheme.glassElevatedFill,
        borderRadius: BorderRadius.circular(StudioRadius.card),
        border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () {
              setState(() {
                if (isCollapsed) {
                  _collapsedSections.remove(title);
                } else {
                  _collapsedSections.add(title);
                }
              });
            },
            child: Row(
              children: [
                Icon(icon, size: 14, color: StudioTheme.accentCyanBright),
                const SizedBox(width: 7),
                Text(
                  title,
                  style: StudioText.sectionHeader.copyWith(
                    color: StudioTheme.textPrimary,
                    fontSize: 12,
                  ),
                ),
                const Spacer(),
                ?trailing,
                Icon(
                  isCollapsed
                      ? Icons.keyboard_arrow_down_rounded
                      : Icons.keyboard_arrow_up_rounded,
                  size: 16,
                  color: StudioTheme.textMuted,
                ),
              ],
            ),
          ),
          if (!isCollapsed) ...[
            const SizedBox(height: 10),
            ...children,
          ],
        ],
      ),
    );
  }

  bool _hasTrackFor(String nodeId, AnimProperty prop) {
    final anim = controller.document.animations[nodeId];
    if (anim == null) return false;
    final track = anim.tracks[prop];
    return track != null && track.keyframes.isNotEmpty;
  }

  Widget _buildNodeInspector(BuildContext context, Node node) {
    final t = node.transform;
    final b = node.localBounds;
    final docColors = controller.documentColors;
    final visualW = (b.width * t.scaleX).abs();
    final visualH = (b.height * t.scaleY).abs();

    final hasKeyX = _hasTrackFor(node.id, AnimProperty.x);
    final hasKeyY = _hasTrackFor(node.id, AnimProperty.y);
    final hasKeyRot = _hasTrackFor(node.id, AnimProperty.rotation);
    final hasKeyOp = _hasTrackFor(node.id, AnimProperty.opacity);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Object Identity & Quick Key Pose Bento Card
        Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: StudioTheme.obsidianElevated,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: _StatefulTextRow(
                  key: ValueKey('name-${node.id}'),
                  label: node.typeName,
                  value: node.name.isNotEmpty ? node.name : node.typeName,
                  onSubmitted: (val) {
                    controller.updateNode(node.id, (n) => n.withBase(name: val), label: 'Rename');
                  },
                ),
              ),
              const SizedBox(width: 6),
              Tooltip(
                message: 'Key Pose at ${controller.currentTime.toStringAsFixed(2)}s',
                child: InkWell(
                  onTap: () => controller.keyCurrentPoseForSelected(),
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 34,
                    padding: const EdgeInsets.symmetric(horizontal: 9),
                    decoration: BoxDecoration(
                      color: StudioTheme.accentAmberSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.diamond, size: 11, color: StudioTheme.accentAmberBright),
                        SizedBox(width: 4),
                        Text(
                          'Key',
                          style: TextStyle(
                            color: StudioTheme.accentAmberBright,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),

        // 2. Transform & Visual Opacity Bento Card
        _bentoCard(
          title: 'Transform & Opacity',
          icon: Icons.open_with_rounded,
          children: [
            Row(
              children: [
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'X',
                    value: t.x,
                    isKeyframed: hasKeyX,
                    onToggleKeyframe: () =>
                        controller.setKeyframe(node.id, AnimProperty.x, controller.currentTime, t.x),
                    onChanged: (val, {required isScrubbing}) {
                      controller.updateAnimatableProperty(
                        node.id,
                        AnimProperty.x,
                        val,
                        (n) => n.withBase(transform: n.transform.copyWith(x: val)),
                        label: 'Move X',
                        mergeKey: 'prop-x-${node.id}',
                        merge: isScrubbing,
                      );
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'Y',
                    value: t.y,
                    isKeyframed: hasKeyY,
                    onToggleKeyframe: () =>
                        controller.setKeyframe(node.id, AnimProperty.y, controller.currentTime, t.y),
                    onChanged: (val, {required isScrubbing}) {
                      controller.updateAnimatableProperty(
                        node.id,
                        AnimProperty.y,
                        val,
                        (n) => n.withBase(transform: n.transform.copyWith(y: val)),
                        label: 'Move Y',
                        mergeKey: 'prop-y-${node.id}',
                        merge: isScrubbing,
                      );
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'W',
                    value: visualW,
                    min: 1.0,
                    readOnly: node is! RectNode && node is! EllipseNode,
                    onChanged: (val, {required isScrubbing}) {
                      if (val <= 0) return;
                      if (node is RectNode) {
                        controller.updateNode(
                          node.id,
                          (n) => (n as RectNode).copyWith(
                            width: val,
                            transform: n.transform.copyWith(scaleX: 1.0),
                          ),
                          label: 'Resize Width',
                          mergeKey: 'prop-w-${node.id}',
                          merge: isScrubbing,
                        );
                      } else if (node is EllipseNode) {
                        controller.updateNode(
                          node.id,
                          (n) => (n as EllipseNode).copyWith(
                            rx: val / 2,
                            transform: n.transform.copyWith(scaleX: 1.0),
                          ),
                          label: 'Resize Width',
                          mergeKey: 'prop-w-${node.id}',
                          merge: isScrubbing,
                        );
                      }
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'H',
                    value: visualH,
                    min: 1.0,
                    readOnly: node is! RectNode && node is! EllipseNode,
                    onChanged: (val, {required isScrubbing}) {
                      if (val <= 0) return;
                      if (node is RectNode) {
                        controller.updateNode(
                          node.id,
                          (n) => (n as RectNode).copyWith(
                            height: val,
                            transform: n.transform.copyWith(scaleY: 1.0),
                          ),
                          label: 'Resize Height',
                          mergeKey: 'prop-h-${node.id}',
                          merge: isScrubbing,
                        );
                      } else if (node is EllipseNode) {
                        controller.updateNode(
                          node.id,
                          (n) => (n as EllipseNode).copyWith(
                            ry: val / 2,
                            transform: n.transform.copyWith(scaleY: 1.0),
                          ),
                          label: 'Resize Height',
                          mergeKey: 'prop-h-${node.id}',
                          merge: isScrubbing,
                        );
                      }
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'R',
                    value: t.rotation,
                    suffix: '°',
                    isKeyframed: hasKeyRot,
                    onToggleKeyframe: () => controller.setKeyframe(
                      node.id,
                      AnimProperty.rotation,
                      controller.currentTime,
                      t.rotation,
                    ),
                    onChanged: (val, {required isScrubbing}) {
                      controller.updateAnimatableProperty(
                        node.id,
                        AnimProperty.rotation,
                        val % 360,
                        (n) => n.withBase(
                          transform: n.transform.withOrigin(b.center).copyWith(rotation: val % 360),
                        ),
                        label: 'Rotate',
                        mergeKey: 'prop-rot-${node.id}',
                        merge: isScrubbing,
                      );
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'Op',
                    value: (node.opacity * 100).roundToDouble(),
                    min: 0.0,
                    max: 100.0,
                    decimals: 0,
                    suffix: '%',
                    isKeyframed: hasKeyOp,
                    onToggleKeyframe: () => controller.setKeyframe(
                      node.id,
                      AnimProperty.opacity,
                      controller.currentTime,
                      node.opacity,
                    ),
                    onChanged: (val, {required isScrubbing}) {
                      final op = (val / 100.0).clamp(0.0, 1.0);
                      controller.updateAnimatableProperty(
                        node.id,
                        AnimProperty.opacity,
                        op,
                        (n) => n.withBase(opacity: op),
                        label: 'Change Opacity',
                        mergeKey: 'prop-op-${node.id}',
                        merge: isScrubbing,
                      );
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Visual Touch/Stylus Opacity Slider
            _sliderRow(
              label: 'Opacity',
              value: (node.opacity * 100).clamp(0.0, 100.0),
              min: 0.0,
              max: 100.0,
              onChanged: (val) {
                final op = (val / 100.0).clamp(0.0, 1.0);
                controller.updateAnimatableProperty(
                  node.id,
                  AnimProperty.opacity,
                  op,
                  (n) => n.withBase(opacity: op),
                  label: 'Change Opacity',
                  mergeKey: 'prop-op-slide-${node.id}',
                  merge: true,
                );
              },
              onChangeEnd: (_) => controller.commitMerge(),
            ),
            if (node is RectNode) ...[
              const SizedBox(height: 4),
              _sliderRow(
                label: 'Radius',
                value: node.cornerRadius,
                min: 0.0,
                max: ((node.width < node.height ? node.width : node.height) / 2).clamp(1.0, 200.0),
                onChanged: (val) {
                  controller.updateNode(
                    node.id,
                    (n) => (n as RectNode).copyWith(cornerRadius: val),
                    label: 'Corner Radius',
                    mergeKey: 'corner-r-${node.id}',
                    merge: true,
                  );
                },
                onChangeEnd: (_) => controller.commitMerge(),
              ),
            ],
          ],
        ),

        // Dynamic Freehand Brush Re-fitting Bento Card
        if (node is PathNode && node.samples != null && node.samples!.isNotEmpty)
          _bentoCard(
            title: 'Brush Thickness',
            icon: Icons.brush_outlined,
            children: [
              _sliderRow(
                label: 'Size',
                value: _activeFreehandSize,
                min: 1.0,
                max: 64.0,
                onChanged: (val) {
                  setState(() => _activeFreehandSize = val);
                  controller.reStyleStrokeWidth(node.id, val, merge: true);
                },
                onChangeEnd: (_) => controller.commitMerge(),
              ),
            ],
          ),

        // 3. Shape Appearance (Fill, Stroke & 1-Tap Quick Swatches) Bento Card
        if (node is ShapeNode)
          _bentoCard(
            title: 'Appearance',
            icon: Icons.palette_outlined,
            children: [
              _colorPickerRow(
                context: context,
                label: 'Fill',
                color: node.style.fill,
                enabled: node.style.hasFill,
                docColors: docColors,
                onToggle: (has) {
                  final newFill = has ? (node.style.fill ?? controller.primaryColor) : null;
                  controller.updateNode(
                    node.id,
                    (n) => (n as ShapeNode)
                        .withStyle(node.style.copyWith(fill: newFill, clearFill: !has)),
                    label: 'Toggle Fill',
                  );
                },
                onPick: (c) {
                  controller.updateAnimatableProperty(
                    node.id,
                    AnimProperty.fill,
                    c.value.toDouble(),
                    (n) => (n as ShapeNode).withStyle((n).style.copyWith(fill: c)),
                    label: 'Change Fill Color',
                  );
                },
              ),
              const SizedBox(height: 8),
              // 1-Tap Quick Swatch Palette Strip for instant recoloring
              _buildQuickSwatchStrip(
                docColors: docColors,
                activeColor: node.style.hasFill ? node.style.fill : node.style.stroke,
                onSelectSwatch: (c) {
                  if (node.style.hasFill || !node.style.hasStroke) {
                    controller.updateAnimatableProperty(
                      node.id,
                      AnimProperty.fill,
                      c.value.toDouble(),
                      (n) => (n as ShapeNode).withStyle((n).style.copyWith(fill: c)),
                      label: 'Change Fill Color',
                    );
                  } else {
                    controller.updateAnimatableProperty(
                      node.id,
                      AnimProperty.stroke,
                      c.value.toDouble(),
                      (n) => (n as ShapeNode).withStyle((n).style.copyWith(stroke: c)),
                      label: 'Change Stroke Color',
                    );
                  }
                },
              ),
              const SizedBox(height: 10),
              _colorPickerRow(
                context: context,
                label: 'Stroke',
                color: node.style.stroke,
                enabled: node.style.hasStroke,
                docColors: docColors,
                trailingPillText:
                    node.style.hasStroke ? '${node.style.strokeWidth.toStringAsFixed(1)}px' : null,
                onToggle: (has) {
                  final newStroke =
                      has ? (node.style.stroke ?? const RgbaColor(0xFF818CF8)) : null;
                  controller.updateNode(
                    node.id,
                    (n) => (n as ShapeNode)
                        .withStyle(node.style.copyWith(stroke: newStroke, clearStroke: !has)),
                    label: 'Toggle Stroke',
                  );
                },
                onPick: (c) {
                  controller.updateAnimatableProperty(
                    node.id,
                    AnimProperty.stroke,
                    c.value.toDouble(),
                    (n) => (n as ShapeNode).withStyle((n).style.copyWith(stroke: c)),
                    label: 'Change Stroke Color',
                  );
                },
              ),
              if (node.style.hasStroke) ...[
                const SizedBox(height: 8),
                _sliderRow(
                  label: 'Width',
                  value: node.style.strokeWidth.clamp(0.5, 48.0),
                  min: 0.5,
                  max: 48.0,
                  onChanged: (val) {
                    controller.updateAnimatableProperty(
                      node.id,
                      AnimProperty.strokeWidth,
                      val,
                      (n) => (n as ShapeNode).withStyle((n).style.copyWith(strokeWidth: val)),
                      label: 'Stroke Width',
                      mergeKey: 'stroke-w-${node.id}',
                      merge: true,
                    );
                  },
                  onChangeEnd: (_) => controller.commitMerge(),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const SizedBox(
                      width: 38,
                      child: Text('Cap', style: TextStyle(color: StudioTheme.textMuted, fontSize: 11)),
                    ),
                    Expanded(
                      child: _segmentedEnumRow<StrokeCap>(
                        current: node.style.strokeCap,
                        values: const [
                          (StrokeCap.butt, 'Butt'),
                          (StrokeCap.round, 'Round'),
                          (StrokeCap.square, 'Square'),
                        ],
                        onSelect: (cap) {
                          controller.updateNode(
                            node.id,
                            (n) => (n as ShapeNode).withStyle(node.style.copyWith(strokeCap: cap)),
                            label: 'Stroke Cap',
                          );
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const SizedBox(
                      width: 38,
                      child:
                          Text('Join', style: TextStyle(color: StudioTheme.textMuted, fontSize: 11)),
                    ),
                    Expanded(
                      child: _segmentedEnumRow<StrokeJoin>(
                        current: node.style.strokeJoin,
                        values: const [
                          (StrokeJoin.miter, 'Miter'),
                          (StrokeJoin.round, 'Round'),
                          (StrokeJoin.bevel, 'Bevel'),
                        ],
                        onSelect: (join) {
                          controller.updateNode(
                            node.id,
                            (n) =>
                                (n as ShapeNode).withStyle(node.style.copyWith(strokeJoin: join)),
                            label: 'Stroke Join',
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),

        // Typography Bento Card (for TextNode)
        if (node is TextNode)
          _bentoCard(
            title: 'Typography',
            icon: Icons.text_fields_rounded,
            children: [
              _StatefulTextRow(
                key: ValueKey('text-${node.id}'),
                label: 'Text',
                value: node.text,
                onSubmitted: (val) {
                  controller.updateNode(
                    node.id,
                    (n) => (n as TextNode).copyWith(text: val),
                    label: 'Edit Text',
                  );
                },
              ),
              const SizedBox(height: 8),
              ScrubbableNumberInput(
                label: 'Size',
                value: node.fontSize,
                min: 8.0,
                max: 160.0,
                suffix: 'px',
                onChanged: (val, {required isScrubbing}) {
                  controller.updateNode(
                    node.id,
                    (n) => (n as TextNode).copyWith(fontSize: val),
                    label: 'Font Size',
                    mergeKey: 'font-sz-${node.id}',
                    merge: isScrubbing,
                  );
                },
                onScrubEnd: controller.commitMerge,
              ),
              const SizedBox(height: 8),
              _colorPickerRow(
                context: context,
                label: 'Color',
                color: node.fill,
                enabled: true,
                docColors: docColors,
                onToggle: (_) {},
                onPick: (c) {
                  controller.updateAnimatableProperty(
                    node.id,
                    AnimProperty.fill,
                    c.value.toDouble(),
                    (n) => (n as TextNode).copyWith(fill: c),
                    label: 'Text Color',
                  );
                },
              ),
            ],
          ),

        // 4. Vector Geometry & Layer Order Bento Card
        _bentoCard(
          title: node is PathNode
              ? 'Vector Path (${node.path.anchorCount} pts)'
              : 'Geometry & Depth',
          icon: Icons.auto_awesome_mosaic_outlined,
          children: [
            Row(
              children: [
                if (node is RectNode || node is EllipseNode) ...[
                  Expanded(
                    flex: 2,
                    child: _compactOrderBtn(
                      Icons.timeline,
                      'To Path',
                      controller.convertSelectedToPath,
                    ),
                  ),
                  const SizedBox(width: 6),
                ] else if (node is PathNode) ...[
                  Expanded(
                    flex: 2,
                    child: _compactOrderBtn(
                      Icons.auto_fix_high,
                      'Simplify',
                      () => controller.simplifySelectedPath(),
                    ),
                  ),
                  const SizedBox(width: 6),
                ],
                Expanded(
                  child: _compactOrderBtn(
                    Icons.flip,
                    'Flip X',
                    () => controller.flipSelected(horizontal: true),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _compactOrderBtn(
                    Icons.flip_camera_android_outlined,
                    'Flip Y',
                    () => controller.flipSelected(horizontal: false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: _compactOrderBtn(
                    Icons.vertical_align_top_rounded,
                    'Front',
                    () => controller.bringToFront(node.id),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _compactOrderBtn(
                    Icons.arrow_upward_rounded,
                    'Up',
                    () => controller.bringForward(node.id),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _compactOrderBtn(
                    Icons.arrow_downward_rounded,
                    'Down',
                    () => controller.sendBackward(node.id),
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: _compactOrderBtn(
                    Icons.vertical_align_bottom_rounded,
                    'Back',
                    () => controller.sendToBack(node.id),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildQuickSwatchStrip({
    required List<RgbaColor> docColors,
    required RgbaColor? activeColor,
    required ValueChanged<RgbaColor> onSelectSwatch,
  }) {
    final studioSwatches = <RgbaColor>[
      const RgbaColor(0xFF6366F1), // Electric Indigo
      const RgbaColor(0xFF818CF8), // Periwinkle
      const RgbaColor(0xFFF43F5E), // Coral-Rose
      const RgbaColor(0xFFFB7185), // Rose Bright
      const RgbaColor(0xFF10B981), // Mint Emerald
      const RgbaColor(0xFFF59E0B), // Warm Amber
      const RgbaColor(0xFF38BDF8), // Sky Blue
      const RgbaColor(0xFFFAFAFA), // Crisp White
    ];
    final combined = <RgbaColor>[
      ...docColors,
      for (final s in studioSwatches)
        if (!docColors.contains(s)) s,
    ].take(8).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (docColors.isNotEmpty) ...[
          Row(
            children: [
              Text(
                'Document Colors',
                style: StudioText.caption.copyWith(fontSize: 10, color: StudioTheme.textMuted),
              ),
              const Spacer(),
              Text(
                '${docColors.length}',
                style: StudioText.monoSmall.copyWith(fontSize: 9.5, color: StudioTheme.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 5),
        ],
        Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: StudioTheme.obsidianVoid,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final swatch in combined)
                GestureDetector(
                  onTap: () {
                    StudioHaptics.selection();
                    onSelectSwatch(swatch);
                  },
                  child: Container(
                    width: 18,
                    height: 18,
                    decoration: BoxDecoration(
                      color: Color(swatch.value),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: activeColor == swatch ? StudioTheme.textPrimary : Colors.transparent,
                        width: 1.6,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _compactOrderBtn(IconData icon, String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 32,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: StudioTheme.obsidianVoid,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 12.5, color: StudioTheme.accentCyanBright),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: StudioTheme.textPrimary,
                fontSize: 10.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMultiSelectionInspector(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle('Multi-Selection (${controller.selectedNodeIds.length})'),
        const SizedBox(height: 6),
        FilledButton.icon(
          style: FilledButton.styleFrom(
            backgroundColor: StudioTheme.accentCyan,
            foregroundColor: StudioTheme.obsidianVoid,
          ),
          icon: const Icon(Icons.folder_outlined, size: 16),
          label: const Text('Group Selection', style: TextStyle(fontWeight: FontWeight.w600)),
          onPressed: () => controller.groupSelected(),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: StudioTheme.textPrimary,
            side: const BorderSide(color: StudioTheme.obsidianBorderBright),
          ),
          icon: const Icon(Icons.copy, size: 15),
          label: const Text('Duplicate'),
          onPressed: () => controller.duplicateSelected(),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: StudioTheme.dangerCrimson,
            side: const BorderSide(color: StudioTheme.obsidianBorder),
          ),
          icon: const Icon(Icons.delete_outline, size: 16),
          label: const Text('Delete'),
          onPressed: () => controller.deleteSelected(),
        ),
      ],
    );
  }

  Widget _buildDocumentInspector(BuildContext context) {
    final doc = controller.document;
    final docColors = controller.documentColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _bentoCard(
          title: 'Artboard Stage',
          icon: Icons.aspect_ratio_rounded,
          children: [
            Row(
              children: [
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'W',
                    value: doc.width,
                    min: 64,
                    max: 8192,
                    decimals: 0,
                    onChanged: (w, {required isScrubbing}) {
                      controller.execute(
                        UpdateDocumentCommand(
                          (d) => d.copyWith(width: w),
                          label: 'Resize Artboard W',
                        ),
                        merge: isScrubbing,
                      );
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'H',
                    value: doc.height,
                    min: 64,
                    max: 8192,
                    decimals: 0,
                    onChanged: (h, {required isScrubbing}) {
                      controller.execute(
                        UpdateDocumentCommand(
                          (d) => d.copyWith(height: h),
                          label: 'Resize Artboard H',
                        ),
                        merge: isScrubbing,
                      );
                    },
                    onScrubEnd: controller.commitMerge,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _colorPickerRow(
              context: context,
              label: 'Backdrop',
              color: doc.background,
              enabled: doc.background != null,
              docColors: docColors,
              onToggle: (has) {
                final newBg = has ? const RgbaColor(0xFF121317) : null;
                controller.execute(
                  UpdateDocumentCommand(
                    (d) => d.copyWith(background: newBg, clearBackground: !has),
                    label: 'Canvas Background',
                  ),
                  merge: false,
                );
              },
              onPick: (c) {
                controller.execute(
                  UpdateDocumentCommand(
                    (d) => d.copyWith(background: c),
                    label: 'Canvas Background',
                  ),
                  merge: false,
                );
              },
            ),
          ],
        ),
        _bentoCard(
          title: 'Motion Timeline',
          icon: Icons.movie_filter_outlined,
          children: [
            Row(
              children: [
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'Dur',
                    value: doc.duration,
                    min: 0.5,
                    max: 120.0,
                    sensitivity: 0.1,
                    suffix: 's',
                    onChanged: (d, {required isScrubbing}) => controller.setDocumentDuration(d),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ScrubbableNumberInput(
                    label: 'FPS',
                    value: doc.fps,
                    min: 1,
                    max: 120,
                    decimals: 0,
                    onChanged: (f, {required isScrubbing}) => controller.setDocumentFps(f),
                  ),
                ),
              ],
            ),
          ],
        ),
        _bentoCard(
          title: 'Viewport Options',
          icon: Icons.grid_4x4_rounded,
          children: [
            _toggleOptionRow(
              label: 'Show Coordinate Rulers',
              value: controller.showRulers,
              onChanged: (_) => controller.toggleShowRulers(),
            ),
            const SizedBox(height: 6),
            _toggleOptionRow(
              label: 'Show Precision Grid',
              value: controller.showGrid,
              onChanged: (_) => controller.toggleShowGrid(),
            ),
            const SizedBox(height: 6),
            _toggleOptionRow(
              label: 'Clip Stage Overflow',
              value: controller.clipToArtboard,
              onChanged: (_) => controller.toggleClipToArtboard(),
            ),
          ],
        ),
      ],
    );
  }

  Widget _segmentedEnumRow<T>({
    required T current,
    required List<(T, String)> values,
    required void Function(T) onSelect,
  }) {
    return Container(
      height: 28,
      padding: const EdgeInsets.all(2.5),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianVoid,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Row(
        children: [
          for (final (val, label) in values)
            Expanded(
              child: GestureDetector(
                onTap: () => onSelect(val),
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: current == val ? StudioTheme.obsidianCard : Colors.transparent,
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    label,
                    style: TextStyle(
                      color: current == val ? StudioTheme.textPrimary : StudioTheme.textMuted,
                      fontSize: 10.5,
                      fontWeight: current == val ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _toggleOptionRow({
    required String label,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return InkWell(
      onTap: () => onChanged(!value),
      borderRadius: BorderRadius.circular(8),
      child: Container(
        height: 34,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: StudioTheme.obsidianVoid,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: const TextStyle(
                  color: StudioTheme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Container(
              width: 32,
              height: 18,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                color: value ? StudioTheme.accentCyan : StudioTheme.obsidianElevated,
                borderRadius: BorderRadius.circular(9),
              ),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 14,
                height: 14,
                decoration: const BoxDecoration(
                  color: StudioTheme.textPrimary,
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        title,
        style: const TextStyle(
          color: StudioTheme.textSecondary,
          fontSize: 11.5,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }

  Widget _sliderRow({
    required String label,
    required double value,
    required double min,
    required double max,
    required void Function(double) onChanged,
    void Function(double)? onChangeEnd,
  }) {
    final safeMax = max > min ? max : min + 1.0;
    return Row(
      children: [
        SizedBox(
          width: 48,
          child: Text(label, style: const TextStyle(color: StudioTheme.textSecondary, fontSize: 11)),
        ),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: StudioTheme.accentCyan,
              inactiveTrackColor: StudioTheme.obsidianBorder,
              thumbColor: StudioTheme.textPrimary,
              trackHeight: 2.5,
            ),
            child: Slider(
              value: value.clamp(min, safeMax),
              min: min,
              max: safeMax,
              onChanged: onChanged,
              onChangeEnd: onChangeEnd,
            ),
          ),
        ),
        SizedBox(
          width: 30,
          child: Text(
            value.toStringAsFixed(0),
            style: const TextStyle(
              color: StudioTheme.textPrimary,
              fontSize: 11,
              fontFamily: 'monospace',
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  Widget _colorPickerRow({
    required BuildContext context,
    required String label,
    required RgbaColor? color,
    required bool enabled,
    required List<RgbaColor> docColors,
    required void Function(bool) onToggle,
    required void Function(RgbaColor) onPick,
    String? trailingPillText,
  }) {
    final uiColor = color?.toUiColor() ?? Colors.transparent;

    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianVoid,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          GestureDetector(
            onTap: () async {
              if (!enabled) {
                onToggle(true);
                return;
              }
              final picked = await ColorPickerDialog.show(
                context,
                initialColor: color ?? const RgbaColor(0xFF818CF8),
                title: 'Pick $label Color',
                documentColors: docColors,
              );
              if (picked != null) onPick(picked);
            },
            child: Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                color: enabled ? uiColor : StudioTheme.obsidianElevated,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(
                  color: enabled ? Colors.white24 : StudioTheme.obsidianCard,
                ),
              ),
              child: !enabled
                  ? const Icon(Icons.close, size: 12, color: StudioTheme.textMuted)
                  : null,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            label,
            style: const TextStyle(
              color: StudioTheme.textSecondary,
              fontSize: 11.5,
              fontWeight: FontWeight.w500,
            ),
          ),
          const Spacer(),
          if (enabled && color != null)
            GestureDetector(
              onTap: () async {
                final picked = await ColorPickerDialog.show(
                  context,
                  initialColor: color,
                  title: 'Pick $label Color',
                  documentColors: docColors,
                );
                if (picked != null) onPick(picked);
              },
              child: Text(
                color.toHexRgb().toUpperCase(),
                style: const TextStyle(
                  color: StudioTheme.textPrimary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  fontFamily: 'monospace',
                ),
              ),
            )
          else
            GestureDetector(
              onTap: () => onToggle(true),
              child: const Text(
                'None',
                style: TextStyle(color: StudioTheme.textMuted, fontSize: 11),
              ),
            ),
          if (trailingPillText != null) ...[
            const SizedBox(width: 6),
            Text(
              trailingPillText,
              style: const TextStyle(
                color: StudioTheme.textMuted,
                fontSize: 10.5,
                fontFamily: 'monospace',
              ),
            ),
          ],
          const SizedBox(width: 6),
          InkWell(
            onTap: () => onToggle(!enabled),
            child: Icon(
              enabled ? Icons.visibility_outlined : Icons.visibility_off_outlined,
              size: 14,
              color: enabled ? StudioTheme.textSecondary : StudioTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatefulTextRow extends StatefulWidget {
  const _StatefulTextRow({
    super.key,
    required this.label,
    required this.value,
    required this.onSubmitted,
  });

  final String label;
  final String value;
  final void Function(String) onSubmitted;

  @override
  State<_StatefulTextRow> createState() => _StatefulTextRowState();
}

class _StatefulTextRowState extends State<_StatefulTextRow> {
  late final TextEditingController _ctrl;
  late final FocusNode _focus;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.value);
    _focus = FocusNode();
    _focus.addListener(() {
      if (!_focus.hasFocus && _ctrl.text != widget.value) {
        widget.onSubmitted(_ctrl.text);
      }
    });
  }

  @override
  void didUpdateWidget(covariant _StatefulTextRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_focus.hasFocus && oldWidget.value != widget.value) {
      _ctrl.text = widget.value;
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 34,
      padding: const EdgeInsets.only(left: 4),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianVoid,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: _focus.hasFocus ? StudioTheme.accentCyan : Colors.transparent,
          width: 1.2,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
            decoration: BoxDecoration(
              color: StudioTheme.obsidianElevated,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              widget.label,
              style: const TextStyle(
                color: StudioTheme.textSecondary,
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          Expanded(
            child: TextField(
              controller: _ctrl,
              focusNode: _focus,
              style: const TextStyle(
                color: StudioTheme.textPrimary,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                border: InputBorder.none,
              ),
              onSubmitted: widget.onSubmitted,
            ),
          ),
        ],
      ),
    );
  }
}

import 'dart:math' as math;
import 'package:flutter/material.dart' hide Easing;
import '../core/core.dart';
import 'easing_picker_dialog.dart';
import 'editor_controller.dart';
import 'theme/studio_theme.dart';
import 'timeline_settings_dialog.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_feedback.dart';
import 'widgets/studio_icons.dart';

/// Comprehensive multi-track animation timeline with synchronized vertical scrolling,
/// full scene object tracks when unselected, keyframe dragging, frame snapping,
/// onion skinning, horizontal timeline zoom, and easing curve inspection.
class TimelineView extends StatefulWidget {
  const TimelineView({
    super.key,
    required this.controller,
  });

  final EditorController controller;

  @override
  State<TimelineView> createState() => _TimelineViewState();
}

class _TimelineViewState extends State<TimelineView> {
  EditorController get controller => widget.controller;

  static const double _headerWidth = 200.0;
  static const double _rowHeight = 30.0;

  // Dragging keyframe state
  SelectedKeyframe? _draggingKeyframe;
  double? _dragInitialTime;

  final ScrollController _horizontalScrollController = ScrollController();
  final ScrollController _leftVerticalScroll = ScrollController();
  final ScrollController _rightVerticalScroll = ScrollController();
  bool _isSyncingVerticalScroll = false;

  @override
  void initState() {
    super.initState();
    _leftVerticalScroll.addListener(_onLeftScroll);
    _rightVerticalScroll.addListener(_onRightScroll);
  }

  void _onLeftScroll() {
    if (_isSyncingVerticalScroll) return;
    if (_rightVerticalScroll.hasClients) {
      _isSyncingVerticalScroll = true;
      _rightVerticalScroll.jumpTo(
        _leftVerticalScroll.offset.clamp(
          0.0,
          _rightVerticalScroll.position.maxScrollExtent,
        ),
      );
      _isSyncingVerticalScroll = false;
    }
  }

  void _onRightScroll() {
    if (_isSyncingVerticalScroll) return;
    if (_leftVerticalScroll.hasClients) {
      _isSyncingVerticalScroll = true;
      _leftVerticalScroll.jumpTo(
        _rightVerticalScroll.offset.clamp(
          0.0,
          _leftVerticalScroll.position.maxScrollExtent,
        ),
      );
      _isSyncingVerticalScroll = false;
    }
  }

  @override
  void dispose() {
    _leftVerticalScroll.removeListener(_onLeftScroll);
    _rightVerticalScroll.removeListener(_onRightScroll);
    _leftVerticalScroll.dispose();
    _rightVerticalScroll.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  Document? _cachedTrackNodesDoc;
  List<Node> _cachedTrackNodes = const [];

  /// Collects all non-group scene objects (prioritizing unlocked and animated nodes)
  /// so the timeline dope-sheet is always populated even when no single node is selected.
  /// Cached in O(1) by [Document] identity so scrolling or playback never re-walks the tree.
  List<Node> _getSceneTrackNodes() {
    final doc = controller.document;
    if (identical(_cachedTrackNodesDoc, doc)) {
      return _cachedTrackNodes;
    }
    final unlockedOrAnimated = <Node>[];
    final lockedGuides = <Node>[];
    for (final n in doc.walk()) {
      if (n is GroupNode) continue;
      final isAnimated = doc.animations.containsKey(n.id);
      if (!n.locked || isAnimated) {
        unlockedOrAnimated.add(n);
      } else {
        lockedGuides.add(n);
      }
    }
    _cachedTrackNodesDoc = doc;
    _cachedTrackNodes = [...unlockedOrAnimated.reversed, ...lockedGuides.reversed];
    return _cachedTrackNodes;
  }

  @override
  Widget build(BuildContext context) {
    // Listen ONLY to [controller] (document, selection, collapse state) at the root!
    // High-frequency 120Hz [playheadNotifier] updates are isolated to the Timecode pill,
    // Ruler painter, and Playhead line painter so 250 track rows never rebuild during playback.
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final isCollapsed = controller.isTimelineCollapsed;
        final highLoadPlaying =
            controller.isPlaying && controller.document.animations.length > 80;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          height: isCollapsed ? 48.0 : 220.0,
          child: GlassPod(
            borderRadius: StudioRadius.island,
            enableBlur: !highLoadPlaying,
            child: ClipRect(
              child: isCollapsed
                  ? _buildControlBar(true)
                  : Column(
                      children: [
                        // 1. Playback & Transport Header Bar
                        _buildControlBar(false),

                        // 2. Expanded Multi-Track Dope-Sheet
                        Expanded(
                          child: Row(
                            children: [
                              // Left Column: Track Headers
                              _buildTrackHeadersColumn(),
                              // Right Column: Time Ruler & Keyframe Lanes
                              Expanded(
                                child: _buildTimelineLanesColumn(),
                              ),
                            ],
                          ),
                        ),
                        // 3. Selected Keyframe Action Bar (if a keyframe is selected)
                        if (controller.selectedKeyframe != null)
                          _buildSelectedKeyframeBar(),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }

  // --- Header & Transport Controls ---

  Widget _buildControlBar(bool isCollapsed) {
    final doc = controller.document;

    return Container(
      height: isCollapsed ? null : 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      color: Colors.transparent,
      child: Row(
        children: [
          // Collapse / Expand Pill Toggle
          InkWell(
            onTap: () {
              StudioHaptics.selection();
              controller.toggleTimelineCollapsed();
            },
            borderRadius: BorderRadius.circular(StudioRadius.pill),
            child: Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: StudioTheme.glassElevatedFill,
                borderRadius: BorderRadius.circular(StudioRadius.pill),
                border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
              ),
              child: Icon(
                isCollapsed ? Icons.keyboard_arrow_up_rounded : Icons.keyboard_arrow_down_rounded,
                color: StudioTheme.textSecondary,
                size: 18,
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Transport Pill Cluster
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 3),
            decoration: BoxDecoration(
              color: StudioTheme.glassRecessedFill,
              borderRadius: BorderRadius.circular(StudioRadius.control),
              border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.skip_previous_rounded, color: StudioTheme.textSecondary, size: 16),
                  tooltip: 'Rewind to 0.0s',
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () {
                    controller.pause();
                    controller.seek(0.0);
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_left_rounded, color: StudioTheme.textSecondary, size: 17),
                  tooltip: 'Previous Keyframe',
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: controller.jumpToPrevKeyframe,
                ),
                const SizedBox(width: 3),
                // Coral-Rose Play / Pause Button with bespoke StudioIcon
                InkWell(
                  onTap: controller.togglePlay,
                  borderRadius: BorderRadius.circular(StudioRadius.pill),
                  child: Container(
                    width: 34,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: StudioTheme.accentAmber,
                      borderRadius: BorderRadius.circular(StudioRadius.pill),
                    ),
                    child: StudioIcon(
                      controller.isPlaying ? StudioIconType.pause : StudioIconType.play,
                      color: StudioTheme.obsidianVoid,
                      size: 14,
                    ),
                  ),
                ),
                const SizedBox(width: 3),
                IconButton(
                  icon: const Icon(Icons.chevron_right_rounded, color: StudioTheme.textSecondary, size: 17),
                  tooltip: 'Next Keyframe',
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: controller.jumpToNextKeyframe,
                ),
                IconButton(
                  icon: StudioIcon(
                    StudioIconType.loop,
                    size: 14,
                    color: controller.loopPlayback ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
                  ),
                  tooltip: 'Loop Playback',
                  padding: EdgeInsets.zero,
                  visualDensity: VisualDensity.compact,
                  style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                  onPressed: () {
                    StudioHaptics.selection();
                    setState(() {
                      controller.loopPlayback = !controller.loopPlayback;
                    });
                  },
                ),
                const SizedBox(width: 2),
                // E6: Slow-Mo / Fast-Forward Playback Speed Pill (0.25x / 0.5x / 1x / 2x)
                Tooltip(
                  message: 'Playback Speed (Tap to cycle 1× / 0.5× / 0.25× / 2×)',
                  child: InkWell(
                    onTap: () {
                      StudioHaptics.selection();
                      controller.cyclePlaybackSpeed();
                    },
                    borderRadius: BorderRadius.circular(StudioRadius.chip),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 4),
                      decoration: BoxDecoration(
                        color: (controller.playbackSpeed - 1.0).abs() > 0.05
                            ? StudioTheme.accentAmber.withValues(alpha: 0.2)
                            : StudioTheme.glassElevatedFill,
                        borderRadius: BorderRadius.circular(StudioRadius.chip),
                        border: Border.all(
                          color: (controller.playbackSpeed - 1.0).abs() > 0.05
                              ? StudioTheme.accentAmberBright.withValues(alpha: 0.65)
                              : StudioTheme.glassRimSubtle,
                          width: 0.8,
                        ),
                      ),
                      child: Text(
                        controller.playbackSpeed == controller.playbackSpeed.roundToDouble()
                            ? '${controller.playbackSpeed.toInt()}×'
                            : '${controller.playbackSpeed}×',
                        style: StudioText.monoSmall.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: (controller.playbackSpeed - 1.0).abs() > 0.05
                              ? StudioTheme.accentAmberBright
                              : StudioTheme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(width: 10),

          // Isolated 120Hz Timecode & Frame Readout Pill (JetBrainsMono tabular)
          ValueListenableBuilder<double>(
            valueListenable: controller.playheadNotifier,
            builder: (context, _, _) {
              final currentTime = controller.currentTime;
              final currentFrame = controller.currentFrame;
              final totalFrames = controller.totalFrames;
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: StudioTheme.glassElevatedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.pill),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: Text(
                  '${currentTime.toStringAsFixed(2)}s  •  F$currentFrame / $totalFrames',
                  style: StudioText.monoReadout,
                ),
              );
            },
          ),

          const Spacer(),

          // Rive-Style Explicit `● Auto-Key` Recording Badge (Borderless Tonal Pill)
          InkWell(
            onTap: controller.toggleAutoKey,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: controller.autoKeyEnabled
                    ? StudioTheme.accentAmberSurface
                    : StudioTheme.obsidianElevated,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: controller.autoKeyEnabled
                          ? StudioTheme.accentAmberBright
                          : StudioTheme.textMuted,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Auto-Key',
                    style: TextStyle(
                      color: controller.autoKeyEnabled
                          ? StudioTheme.accentAmberBright
                          : StudioTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Key Pose Action (Borderless Tonal Pill)
          if (controller.selectedNodeIds.isNotEmpty) ...[
            InkWell(
              onTap: () => controller.keyCurrentPoseForSelected(),
              borderRadius: BorderRadius.circular(6),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: StudioTheme.obsidianElevated,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.diamond, size: 10, color: StudioTheme.accentAmber),
                    SizedBox(width: 5),
                    Text(
                      'Key Pose',
                      style: TextStyle(
                        color: StudioTheme.textPrimary,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
          ],

          // Onion Skin Toggle Pill (Borderless Tonal Pill)
          InkWell(
            onTap: controller.toggleOnionSkin,
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
              decoration: BoxDecoration(
                color: controller.onionSkinEnabled
                    ? StudioTheme.accentCyanSurface
                    : StudioTheme.obsidianElevated,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.layers_outlined,
                    size: 13,
                    color: controller.onionSkinEnabled
                        ? StudioTheme.accentCyanBright
                        : StudioTheme.textSecondary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Onion',
                    style: TextStyle(
                      color: controller.onionSkinEnabled
                          ? StudioTheme.accentCyanBright
                          : StudioTheme.textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 6),

          // Timeline Zoom Controls
          if (!isCollapsed) ...[
            IconButton(
              icon: const Icon(Icons.remove, size: 14, color: StudioTheme.textSecondary),
              tooltip: 'Zoom Out Timeline',
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
              onPressed: () => controller.setTimelineZoom(controller.timelineZoom - 0.5),
            ),
            Text(
              '${controller.timelineZoom.toStringAsFixed(1)}x',
              style: const TextStyle(
                color: StudioTheme.textSecondary,
                fontSize: 10.5,
                fontFamily: 'monospace',
              ),
            ),
            IconButton(
              icon: const Icon(Icons.add, size: 14, color: StudioTheme.textSecondary),
              tooltip: 'Zoom In Timeline',
              padding: EdgeInsets.zero,
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
              constraints: const BoxConstraints(minWidth: 22, minHeight: 22),
              onPressed: () => controller.setTimelineZoom(controller.timelineZoom + 0.5),
            ),
          ],

          // Timeline Duration / FPS Settings
          IconButton(
            icon: const Icon(Icons.tune, color: StudioTheme.textSecondary, size: 15),
            tooltip: 'Timeline Duration & FPS (${doc.duration.toStringAsFixed(1)}s @ ${doc.fps.toInt()} FPS)',
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () => TimelineSettingsDialog.show(context, controller),
          ),
        ],
      ),
    );
  }

  // --- Left Column: Track Headers ---

  Widget _buildTrackHeadersColumn() {
    final selectedNode = controller.selectedNodes.isNotEmpty
        ? controller.selectedNodes.first
        : null;
    final animProps = _getRelevantProperties(selectedNode);
    final sceneNodes = selectedNode == null ? _getSceneTrackNodes() : const <Node>[];

    return SizedBox(
      width: _headerWidth,
      child: Column(
        children: [
          // Time Ruler Left Corner
          Container(
            height: 24,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            color: StudioTheme.obsidianVoid,
            child: Row(
              children: [
                Text(
                  selectedNode != null ? 'Channels' : 'Scene Tracks (${sceneNodes.length})',
                  style: const TextStyle(
                    color: StudioTheme.textMuted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const Spacer(),
                if (selectedNode != null)
                  InkWell(
                    onTap: controller.clearSelection,
                    child: const Text(
                      'All Tracks',
                      style: TextStyle(
                        color: StudioTheme.accentCyanBright,
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(color: StudioTheme.obsidianBorder, height: 1),

          // Synchronized Virtualized Track Headers List (`ListView.builder` with fixed `itemExtent`)
          Expanded(
            child: selectedNode != null
                ? ListView.builder(
                    controller: _leftVerticalScroll,
                    padding: EdgeInsets.zero,
                    itemExtent: _rowHeight,
                    itemCount: 1 + animProps.length,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _buildSummaryTrackHeader(selectedNode);
                      }
                      return ValueListenableBuilder<double>(
                        valueListenable: controller.playheadNotifier,
                        builder: (context, _, _) =>
                            _buildPropertyTrackHeader(selectedNode, animProps[index - 1]),
                      );
                    },
                  )
                : ListView.builder(
                    controller: _leftVerticalScroll,
                    padding: EdgeInsets.zero,
                    itemExtent: _rowHeight,
                    itemCount: sceneNodes.length,
                    itemBuilder: (context, index) => _buildSceneObjectTrackHeader(sceneNodes[index]),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildSceneObjectTrackHeader(Node node) {
    final hasAnimations = controller.document.animations.containsKey(node.id);
    Color? swatch;
    if (node is ShapeNode) {
      final c = node.style.fill ?? node.style.stroke;
      if (c != null) swatch = Color(c.value);
    } else if (node is TextNode && node.fill != null) {
      swatch = Color(node.fill!.value);
    }

    return InkWell(
      onTap: () {
        if (!node.locked) {
          controller.selectOnly(node.id);
        }
      },
      child: Container(
        height: _rowHeight,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: const BoxDecoration(
          color: StudioTheme.obsidianVoid,
          border: Border(bottom: BorderSide(color: StudioTheme.obsidianBorder)),
        ),
        child: Row(
          children: [
            if (swatch != null)
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: swatch, shape: BoxShape.circle),
              )
            else
              const Icon(Icons.layers_outlined, size: 12, color: StudioTheme.textSecondary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                node.name.isNotEmpty ? node.name : node.typeName,
                style: TextStyle(
                  color: node.locked ? StudioTheme.textMuted : StudioTheme.textPrimary,
                  fontSize: 11.5,
                  fontWeight: hasAnimations ? FontWeight.w600 : FontWeight.w400,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (node.locked)
              const Icon(Icons.lock_outline, size: 11, color: StudioTheme.textMuted)
            else if (hasAnimations)
              const Icon(Icons.diamond, size: 10, color: StudioTheme.accentAmber)
            else
              const Icon(Icons.chevron_right, size: 13, color: StudioTheme.textMuted),
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryTrackHeader(Node selectedNode) {
    final title = selectedNode.name.isNotEmpty
        ? selectedNode.name
        : selectedNode.typeName;

    return Container(
      height: _rowHeight,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: StudioTheme.obsidianSurface,
        border: Border(bottom: BorderSide(color: StudioTheme.obsidianBorder)),
      ),
      alignment: Alignment.centerLeft,
      child: Row(
        children: [
          const Icon(
            Icons.view_in_ar,
            size: 13,
            color: StudioTheme.accentCyanBright,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: StudioTheme.textPrimary,
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          InkWell(
            onTap: () => controller.keyCurrentPoseForSelected(),
            child: const Tooltip(
              message: 'Key all transform channels at playhead',
              child: Icon(Icons.diamond, size: 11, color: StudioTheme.accentAmber),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPropertyTrackHeader(Node node, AnimProperty prop) {
    final evalNode = controller.renderedDocument.findById(node.id) ?? node;
    final curVal = readProperty(evalNode, prop);
    final anim = controller.document.animations[node.id];
    final track = anim?.tracks[prop];
    final hasKfAtCurrent = track?.indexAt(controller.currentTime) ?? -1;

    String valStr = '';
    if (curVal != null) {
      if (prop.isColor) {
        valStr = RgbaColor(curVal.toInt()).toHexRgb().toUpperCase();
      } else if (prop == AnimProperty.opacity) {
        valStr = '${(curVal * 100).round()}%';
      } else if (prop == AnimProperty.rotation) {
        valStr = '${curVal.toStringAsFixed(1)}°';
      } else {
        valStr = curVal.toStringAsFixed(1);
      }
    }

    return Container(
      height: _rowHeight,
      padding: const EdgeInsets.only(left: 16, right: 10),
      decoration: const BoxDecoration(
        color: StudioTheme.obsidianVoid,
        border: Border(bottom: BorderSide(color: StudioTheme.obsidianBorder)),
      ),
      child: Row(
        children: [
          Icon(_propertyIcon(prop), size: 11, color: StudioTheme.textMuted),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              _propertyLabel(prop),
              style: const TextStyle(
                color: StudioTheme.textSecondary,
                fontSize: 11,
                fontWeight: FontWeight.w500,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            valStr,
            style: TextStyle(
              color: hasKfAtCurrent >= 0 ? StudioTheme.accentAmberBright : StudioTheme.textMuted,
              fontSize: 10.5,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 6),
          // Diamond toggle button for current time
          InkWell(
            onTap: () {
              if (hasKfAtCurrent >= 0) {
                controller.deleteKeyframe(node.id, prop, controller.currentTime);
              } else if (curVal != null) {
                controller.setKeyframe(node.id, prop, controller.currentTime, curVal);
              }
            },
            child: Icon(
              Icons.diamond,
              size: 11,
              color: hasKfAtCurrent >= 0
                  ? StudioTheme.accentAmberBright
                  : StudioTheme.textMuted.withAlpha(90),
            ),
          ),
        ],
      ),
    );
  }

  // --- Right Column: Time Ruler & Keyframe Lanes ---

  Widget _buildTimelineLanesColumn() {
    final doc = controller.document;
    final duration = doc.duration;
    final selectedNode = controller.selectedNodes.isNotEmpty
        ? controller.selectedNodes.first
        : null;
    final animProps = _getRelevantProperties(selectedNode);
    final sceneNodes = selectedNode == null ? _getSceneTrackNodes() : const <Node>[];

    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportWidth = constraints.maxWidth;
        final timelineWidth = math.max(viewportWidth, viewportWidth * controller.timelineZoom);

        return SingleChildScrollView(
          controller: _horizontalScrollController,
          scrollDirection: Axis.horizontal,
          child: SizedBox(
            width: timelineWidth,
            child: Column(
              children: [
                // Time Ruler at Top (Height 24)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragUpdate: (details) {
                    final ratio = (details.localPosition.dx / timelineWidth).clamp(0.0, 1.0);
                    controller.seek(ratio * duration);
                  },
                  onTapDown: (details) {
                    final ratio = (details.localPosition.dx / timelineWidth).clamp(0.0, 1.0);
                    controller.seek(ratio * duration);
                  },
                  child: SizedBox(
                    height: 24,
                    width: timelineWidth,
                    child: ValueListenableBuilder<double>(
                      valueListenable: controller.playheadNotifier,
                      builder: (context, currentTime, _) {
                        return CustomPaint(
                          painter: _TimelineRulerPainter(
                            duration: duration,
                            fps: doc.fps,
                            currentTime: currentTime,
                          ),
                        );
                      },
                    ),
                  ),
                ),
                const Divider(color: StudioTheme.obsidianBorder, height: 1),

                // Synchronized Virtualized Keyframe Lanes (`ListView.builder` with fixed `itemExtent`)
                Expanded(
                  child: Stack(
                    children: [
                      selectedNode != null
                          ? ListView.builder(
                              controller: _rightVerticalScroll,
                              padding: EdgeInsets.zero,
                              itemExtent: _rowHeight,
                              itemCount: 1 + animProps.length,
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  return _buildSummaryLane(timelineWidth, duration, selectedNode.id);
                                }
                                return _buildPropertyLane(
                                  selectedNode,
                                  animProps[index - 1],
                                  timelineWidth,
                                  duration,
                                );
                              },
                            )
                          : ListView.builder(
                              controller: _rightVerticalScroll,
                              padding: EdgeInsets.zero,
                              itemExtent: _rowHeight,
                              itemCount: sceneNodes.length,
                              itemBuilder: (context, index) {
                                final node = sceneNodes[index];
                                return GestureDetector(
                                  behavior: HitTestBehavior.opaque,
                                  onTapDown: (details) {
                                    if (!node.locked) {
                                      controller.selectOnly(node.id);
                                    }
                                    final ratio =
                                        (details.localPosition.dx / timelineWidth).clamp(0.0, 1.0);
                                    controller.seek(ratio * duration);
                                  },
                                  child: _buildSummaryLane(timelineWidth, duration, node.id),
                                );
                              },
                            ),

                      // Overlay Vertical Playhead Line spanning all lanes
                      Positioned.fill(
                        child: IgnorePointer(
                          child: ValueListenableBuilder<double>(
                            valueListenable: controller.playheadNotifier,
                            builder: (context, currentTime, _) {
                              return CustomPaint(
                                painter: _PlayheadLinePainter(
                                  currentTime: currentTime,
                                  duration: duration,
                                ),
                              );
                            },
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
      },
    );
  }

  Widget _buildSummaryLane(double width, double duration, String nodeId) {
    return Container(
      height: _rowHeight,
      decoration: const BoxDecoration(
        color: StudioTheme.obsidianSurface,
        border: Border(bottom: BorderSide(color: StudioTheme.obsidianBorder)),
      ),
      child: CustomPaint(
        size: Size(width, _rowHeight),
        painter: _SummaryKeyframePainter(
          document: controller.document,
          nodeId: nodeId,
          duration: duration,
        ),
      ),
    );
  }

  Widget _buildPropertyLane(Node node, AnimProperty prop, double width, double duration) {
    final anim = controller.document.animations[node.id];
    final track = anim?.tracks[prop];
    final keyframes = track?.keyframes ?? const [];

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) {
        final ratio = (details.localPosition.dx / width).clamp(0.0, 1.0);
        controller.seek(ratio * duration);
      },
      child: Container(
        height: _rowHeight,
        decoration: const BoxDecoration(
          color: StudioTheme.obsidianVoid,
          border: Border(bottom: BorderSide(color: StudioTheme.obsidianBorder)),
        ),
        child: Stack(
          alignment: Alignment.centerLeft,
          children: [
            // Interpolation Connector Bars between adjacent keyframes
            if (keyframes.length >= 2 && duration > 0)
              for (var i = 0; i < keyframes.length - 1; i++)
                Positioned(
                  left: (keyframes[i].time / duration) * width,
                  top: (_rowHeight - 3) / 2,
                  width: math.max(
                    2.0,
                    ((keyframes[i + 1].time - keyframes[i].time) / duration) * width,
                  ),
                  height: 3,
                  child: Container(
                    decoration: BoxDecoration(
                      color: keyframes[i].easing.hold
                          ? StudioTheme.accentAmber.withValues(alpha: 0.35)
                          : StudioTheme.accentCyan.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(1.5),
                    ),
                  ),
                ),
            for (final kf in keyframes)
              _buildKeyframeDiamondWidget(node.id, prop, kf, width, duration),
          ],
        ),
      ),
    );
  }

  Widget _buildKeyframeDiamondWidget(
    String nodeId,
    AnimProperty prop,
    Keyframe kf,
    double timelineWidth,
    double duration,
  ) {
    final isSelected = controller.selectedKeyframe != null &&
        controller.selectedKeyframe!.nodeId == nodeId &&
        controller.selectedKeyframe!.property == prop &&
        (controller.selectedKeyframe!.time - kf.time).abs() < 1e-4;

    final xPos = duration > 0 ? (kf.time / duration) * timelineWidth : 0.0;

    return Positioned(
      left: xPos - 12,
      top: (_rowHeight - 24) / 2,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          controller.selectKeyframe(nodeId, prop, kf.time);
          controller.seek(kf.time);
        },
        onHorizontalDragStart: (_) {
          controller.selectKeyframe(nodeId, prop, kf.time);
          _draggingKeyframe = controller.selectedKeyframe;
          _dragInitialTime = kf.time;
        },
        onHorizontalDragUpdate: (details) {
          if (_draggingKeyframe == null || _dragInitialTime == null) return;
          final dt = (details.delta.dx / timelineWidth) * duration;
          final newTime = (controller.selectedKeyframe!.time + dt).clamp(0.0, duration);
          controller.moveKeyframe(nodeId, prop, controller.selectedKeyframe!.time, newTime, merge: true);
        },
        onHorizontalDragEnd: (_) {
          _draggingKeyframe = null;
          _dragInitialTime = null;
        },
        child: Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          child: CustomPaint(
            size: const Size(15, 15),
            painter: _SingleDiamondPainter(
              isSelected: isSelected,
              hasCustomEasing: !kf.easing.isLinear,
            ),
          ),
        ),
      ),
    );
  }

  // --- Selected Keyframe Action Bar (Alight Motion 1-Tap Easing Preset Strip) ---

  Widget _buildSelectedKeyframeBar() {
    final sel = controller.selectedKeyframe!;
    final kf = controller.getKeyframe(sel.nodeId, sel.property, sel.time);
    if (kf == null) return const SizedBox.shrink();

    const overshootBounce = Easing.cubic(0.34, 1.56, 0.64, 1.0);
    final presets = <(String, Easing)>[
      ('Linear', Easing.linear),
      ('Ease Out', Easing.easeOut),
      ('Ease In-Out', Easing.easeInOut),
      ('Bounce', overshootBounce),
      ('Hold', Easing.step),
    ];

    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: const BoxDecoration(
        color: StudioTheme.obsidianSurface,
        border: Border(top: BorderSide(color: StudioTheme.obsidianBorder)),
      ),
      child: Row(
        children: [
          const Icon(Icons.diamond, color: StudioTheme.accentAmber, size: 11),
          const SizedBox(width: 5),
          Text(
            '${_propertyLabel(sel.property)} @ ${kf.time.toStringAsFixed(2)}s',
            style: const TextStyle(
              color: StudioTheme.textPrimary,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 10),

          // Alight Motion 1-Tap Easing Preset Chips
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final (label, presetEasing) in presets)
                    Padding(
                      padding: const EdgeInsets.only(right: 5),
                      child: InkWell(
                        onTap: () {
                          controller.updateKeyframeEasing(
                            sel.nodeId,
                            sel.property,
                            kf.time,
                            presetEasing,
                          );
                        },
                        borderRadius: BorderRadius.circular(4),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: kf.easing == presetEasing
                                ? StudioTheme.accentCyanSurface
                                : StudioTheme.obsidianVoid,
                            borderRadius: BorderRadius.circular(4),
                            border: Border.all(
                              color: kf.easing == presetEasing
                                  ? StudioTheme.accentCyan
                                  : StudioTheme.obsidianBorder,
                            ),
                          ),
                          child: Text(
                            label,
                            style: TextStyle(
                              color: kf.easing == presetEasing
                                  ? StudioTheme.accentCyanBright
                                  : StudioTheme.textSecondary,
                              fontSize: 10.5,
                              fontWeight: kf.easing == presetEasing
                                  ? FontWeight.w600
                                  : FontWeight.w400,
                            ),
                          ),
                        ),
                      ),
                    ),
                  InkWell(
                    onTap: () async {
                      final newEasing = await EasingPickerDialog.show(
                        context,
                        initialEasing: kf.easing,
                      );
                      if (newEasing != null) {
                        controller.updateKeyframeEasing(
                          sel.nodeId,
                          sel.property,
                          kf.time,
                          newEasing,
                        );
                      }
                    },
                    borderRadius: BorderRadius.circular(4),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                      decoration: BoxDecoration(
                        color: StudioTheme.obsidianElevated,
                        borderRadius: BorderRadius.circular(4),
                        border: Border.all(color: StudioTheme.obsidianBorderBright),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.show_chart, color: StudioTheme.accentCyanBright, size: 11),
                          SizedBox(width: 4),
                          Text(
                            'Curve...',
                            style: TextStyle(color: StudioTheme.textPrimary, fontSize: 10.5),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          const SizedBox(width: 6),
          IconButton(
            icon: const Icon(Icons.delete_outline, color: StudioTheme.dangerCrimson, size: 15),
            tooltip: 'Delete Keyframe',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: () {
              StudioHaptics.destructive();
              controller.deleteKeyframe(sel.nodeId, sel.property, kf.time);
            },
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.close, color: StudioTheme.textMuted, size: 15),
            tooltip: 'Deselect Keyframe',
            padding: EdgeInsets.zero,
            constraints: const BoxConstraints(),
            onPressed: controller.clearKeyframeSelection,
          ),
        ],
      ),
    );
  }

  // --- Helper Methods ---

  List<AnimProperty> _getRelevantProperties(Node? node) {
    if (node == null) return const [];
    final list = <AnimProperty>[
      AnimProperty.x,
      AnimProperty.y,
      AnimProperty.rotation,
      AnimProperty.scaleX,
      AnimProperty.scaleY,
      AnimProperty.opacity,
    ];
    if (node is ShapeNode || node is TextNode) {
      list.add(AnimProperty.fill);
    }
    if (node is ShapeNode) {
      list.add(AnimProperty.stroke);
      list.add(AnimProperty.strokeWidth);
    }
    return list;
  }

  IconData _propertyIcon(AnimProperty prop) {
    return switch (prop) {
      AnimProperty.x => Icons.east,
      AnimProperty.y => Icons.south,
      AnimProperty.rotation => Icons.rotate_right,
      AnimProperty.scaleX => Icons.aspect_ratio,
      AnimProperty.scaleY => Icons.aspect_ratio,
      AnimProperty.opacity => Icons.opacity,
      AnimProperty.fill => Icons.format_color_fill,
      AnimProperty.stroke => Icons.border_color,
      AnimProperty.strokeWidth => Icons.line_weight,
    };
  }

  String _propertyLabel(AnimProperty prop) {
    return switch (prop) {
      AnimProperty.x => 'Position X',
      AnimProperty.y => 'Position Y',
      AnimProperty.rotation => 'Rotation',
      AnimProperty.scaleX => 'Scale X',
      AnimProperty.scaleY => 'Scale Y',
      AnimProperty.opacity => 'Opacity',
      AnimProperty.fill => 'Fill Color',
      AnimProperty.stroke => 'Stroke Color',
      AnimProperty.strokeWidth => 'Stroke Width',
    };
  }
}

// --- Custom Painters ---

/// Draws the time ticks (seconds and frames) across the top ruler with a high-contrast playhead badge.
class _TimelineRulerPainter extends CustomPainter {
  const _TimelineRulerPainter({
    required this.duration,
    required this.fps,
    required this.currentTime,
  });

  final double duration;
  final double fps;
  final double currentTime;

  @override
  void paint(Canvas canvas, Size size) {
    if (duration <= 0) return;

    final bgPaint = Paint()..color = StudioTheme.obsidianVoid;
    canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), bgPaint);

    final tickPaint = Paint()
      ..color = StudioTheme.obsidianBorder
      ..strokeWidth = 1;

    final majorTickPaint = Paint()
      ..color = StudioTheme.obsidianBorderBright
      ..strokeWidth = 1.2;

    const textStyle = TextStyle(
      color: StudioTheme.textSecondary,
      fontSize: 9.5,
      fontFamily: 'monospace',
      fontWeight: FontWeight.w600,
    );

    final stepSeconds = duration > 10 ? 1.0 : (duration > 3 ? 0.5 : 0.25);
    final totalSteps = (duration / stepSeconds).floor();

    for (var i = 0; i <= totalSteps; i++) {
      final t = i * stepSeconds;
      final x = (t / duration) * size.width;

      final isMajor = (t % 0.5).abs() < 1e-4;
      canvas.drawLine(
        Offset(x, size.height - (isMajor ? 10 : 5)),
        Offset(x, size.height),
        isMajor ? majorTickPaint : tickPaint,
      );

      if (isMajor || totalSteps <= 10) {
        final tp = TextPainter(
          text: TextSpan(text: '${t.toStringAsFixed(1)}s', style: textStyle),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + 4, 4));
      }
    }

    // Playhead Pentagon Marker in Cool Teal-Cyan
    final scrubX = (currentTime / duration) * size.width;
    final markerPath = Path()
      ..moveTo(scrubX - 6, 2)
      ..lineTo(scrubX + 6, 2)
      ..lineTo(scrubX + 6, 13)
      ..lineTo(scrubX, 22)
      ..lineTo(scrubX - 6, 13)
      ..close();
    canvas.drawPath(markerPath, Paint()..color = StudioTheme.accentCyanBright);
  }

  @override
  bool shouldRepaint(covariant _TimelineRulerPainter old) =>
      old.duration != duration || old.fps != fps || old.currentTime != currentTime;
}

/// Paints the vertical playhead line down through all timeline lanes.
class _PlayheadLinePainter extends CustomPainter {
  const _PlayheadLinePainter({
    required this.currentTime,
    required this.duration,
  });

  final double currentTime;
  final double duration;

  @override
  void paint(Canvas canvas, Size size) {
    if (duration <= 0) return;
    final x = (currentTime / duration) * size.width;

    final linePaint = Paint()
      ..color = StudioTheme.accentCyanBright
      ..strokeWidth = 1.5;

    canvas.drawLine(Offset(x, 0), Offset(x, size.height), linePaint);
  }

  @override
  bool shouldRepaint(covariant _PlayheadLinePainter old) =>
      old.currentTime != currentTime || old.duration != duration;
}

/// Paints the summary diamond markers and connecting span line in the summary lane.
class _SummaryKeyframePainter extends CustomPainter {
  const _SummaryKeyframePainter({
    required this.document,
    required this.nodeId,
    required this.duration,
  });

  final Document document;
  final String nodeId;
  final double duration;

  @override
  void paint(Canvas canvas, Size size) {
    if (duration <= 0) return;

    final anim = document.animations[nodeId];
    if (anim == null) return;
    final keyframeTimes = <double>{};
    for (final t in anim.tracks.values) {
      for (final k in t.keyframes) {
        keyframeTimes.add(k.time);
      }
    }

    if (keyframeTimes.isEmpty) return;
    final sorted = keyframeTimes.toList()..sort();
    final cy = size.height / 2;

    // Connecting horizontal amber span line between first and last keyframe
    if (sorted.length >= 2) {
      final startX = (sorted.first / duration) * size.width;
      final endX = (sorted.last / duration) * size.width;
      canvas.drawLine(
        Offset(startX, cy),
        Offset(endX, cy),
        Paint()
          ..color = StudioTheme.accentAmber.withValues(alpha: 0.4)
          ..strokeWidth = 2.0,
      );
    }

    final fillPaint = Paint()
      ..color = StudioTheme.accentAmberBright
      ..style = PaintingStyle.fill;
    final borderPaint = Paint()
      ..color = StudioTheme.obsidianVoid
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    for (final time in sorted) {
      final cx = (time / duration) * size.width;
      const r = 5.5;
      final path = Path()
        ..moveTo(cx, cy - r)
        ..lineTo(cx + r, cy)
        ..lineTo(cx, cy + r)
        ..lineTo(cx - r, cy)
        ..close();
      canvas.drawPath(path, fillPaint);
      canvas.drawPath(path, borderPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _SummaryKeyframePainter old) =>
      old.document != document || old.nodeId != nodeId || old.duration != duration;
}

/// Paints an individual keyframe diamond marker with selection and easing indicators.
class _SingleDiamondPainter extends CustomPainter {
  const _SingleDiamondPainter({
    required this.isSelected,
    required this.hasCustomEasing,
  });

  final bool isSelected;
  final bool hasCustomEasing;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    const r = 5.2;

    final path = Path()
      ..moveTo(cx, cy - r)
      ..lineTo(cx + r, cy)
      ..lineTo(cx, cy + r)
      ..lineTo(cx - r, cy)
      ..close();

    final fillPaint = Paint()
      ..color = isSelected
          ? StudioTheme.accentCyanBright
          : (hasCustomEasing ? StudioTheme.accentAmberBright : StudioTheme.accentAmber)
      ..style = PaintingStyle.fill;
    canvas.drawPath(path, fillPaint);

    final borderPaint = Paint()
      ..color = isSelected ? StudioTheme.textPrimary : StudioTheme.obsidianVoid
      ..style = PaintingStyle.stroke
      ..strokeWidth = isSelected ? 1.5 : 1.2;
    canvas.drawPath(path, borderPaint);
  }

  @override
  bool shouldRepaint(covariant _SingleDiamondPainter old) =>
      old.isSelected != isSelected || old.hasCustomEasing != hasCustomEasing;
}

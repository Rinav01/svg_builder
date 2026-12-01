import 'dart:math' as math;
import 'package:flutter/material.dart' hide Easing;
import 'package:flutter/scheduler.dart';
import '../core/core.dart';
import '../render/stroke_renderer.dart';
import 'transform_handles.dart';

enum EditorTool {
  select,
  nodeEdit,
  pen,
  eraser,
  rectangle,
  ellipse,
  star,
  text,
  eyedropper,
}

/// Linearity Move-inspired workspace mode switcher:
/// - [design]: Full-screen vector canvas (timeline auto-collapses for maximum S Pen space).
/// - [animate]: Multi-track keyframe dope-sheet expanded + on-canvas motion trajectory paths + Auto-Key.
enum WorkspaceMode {
  design,
  animate,
}

enum TransformMode {
  translate,
  scale,
  rotate,
}

/// Alignment options for selected nodes relative to the artboard or selection bounds.
enum AlignmentTarget {
  left,
  centerHorizontal,
  right,
  top,
  centerVertical,
  bottom,
}

/// Represents a dynamic smart alignment guide line in document coordinates.
class SmartGuide {
  const SmartGuide({
    required this.isVertical,
    required this.position,
    required this.start,
    required this.end,
    this.label,
  });

  final bool isVertical;
  final double position;
  final double start;
  final double end;
  final String? label;
}

/// Identifies an individual keyframe marker on a specific node track.
class SelectedKeyframe {
  const SelectedKeyframe({
    required this.nodeId,
    required this.property,
    required this.time,
  });

  final String nodeId;
  final AnimProperty property;
  final double time;

  @override
  bool operator ==(Object other) =>
      other is SelectedKeyframe &&
      other.nodeId == nodeId &&
      other.property == property &&
      (other.time - time).abs() < 1e-4;

  @override
  int get hashCode => Object.hash(nodeId, property, (time * 1000).round());
}

/// Central controller bridging document state, timeline animation & history with Flutter UI.
class EditorController extends ChangeNotifier {
  EditorController([Document? initial])
      : _history = History(
          initial ??
              Document(
                width: 1024,
                height: 768,
                background: const RgbaColor(0xFFFFFFFF),
              ).insertNode(
                const GroupNode(id: 'layer_1', name: 'Layer 1'),
              ),
        ) {
    _history.onChanged = (doc) {
      if (_isInteractiveDragging) {
        // Fast-path 120Hz drag: only repaint the isolated canvas layer!
        // Sidebars, Timeline, AppBar, and AutoSave are synced once when the pointer lifts.
        canvasRepaintNotifier.value++;
        return;
      }
      onDocumentChanged?.call(doc);
      notifyListeners();
    };
  }

  final History _history;
  IdGenerator _idGen = IdGenerator();

  /// True while an active pointer is dragging a transform handle, shape preview, or path anchor.
  /// Suppresses expensive global widget tree rebuilds and auto-save timer resets during 120Hz motion.
  bool _isInteractiveDragging = false;
  bool get isInteractiveDragging => _isInteractiveDragging;

  /// High-frequency repaint signal exclusively for [CanvasView] during 120Hz interactive drags.
  final ValueNotifier<int> canvasRepaintNotifier = ValueNotifier<int>(0);

  /// Callback fired only when a command mutates the document (e.g. for debounced auto-save).
  void Function(Document doc)? onDocumentChanged;

  String documentName = 'Untitled Project';
  void setDocumentName(String name) {
    if (documentName != name) {
      documentName = name;
      notifyListeners();
    }
  }

  bool clipToArtboard = false;
  void toggleClipToArtboard() {
    clipToArtboard = !clipToArtboard;
    notifyListeners();
  }

  bool showGrid = true;
  void toggleShowGrid() {
    showGrid = !showGrid;
    notifyListeners();
  }

  bool showRulers = true;
  void toggleShowRulers() {
    showRulers = !showRulers;
    notifyListeners();
  }

  /// Wireframe / X-Ray Outline View Mode (Linearity Curve / Figma Shift+O).
  bool outlineViewMode = false;
  void toggleOutlineViewMode() {
    outlineViewMode = !outlineViewMode;
    canvasRepaintNotifier.value++;
    notifyListeners();
  }

  /// Touch-Modifier Constrain Mode (1:1 squares/circles, aspect-locked scaling, 15° rotation snaps).
  bool constrainProportions = false;
  void toggleConstrainProportions() {
    constrainProportions = !constrainProportions;
    notifyListeners();
  }

  /// Live 120Hz Performance & Framerate Telemetry HUD overlay toggle.
  bool showPerformanceHud = false;
  void togglePerformanceHud() {
    showPerformanceHud = !showPerformanceHud;
    notifyListeners();
  }

  /// Last measured scene graph evaluation time in microseconds (`evaluateAt`).
  int lastEvalMicroseconds = 0;

  /// Generates a unique node ID guaranteed not to collide with any ID in the document.
  String nextId() {
    String id;
    do {
      id = _idGen.next();
    } while (document.contains(id));
    return id;
  }

  // --- Tool State (Defaults to SELECT so tapping objects on canvas immediately selects/drags) ---
  EditorTool _currentTool = EditorTool.select;
  EditorTool _previousTool = EditorTool.select;
  EditorTool get currentTool => _currentTool;
  EditorTool get previousTool => _previousTool;
  set currentTool(EditorTool tool) {
    if (_currentTool != tool) {
      if (_currentTool != EditorTool.eyedropper) {
        _previousTool = _currentTool;
      }
      _currentTool = tool;
      notifyListeners();
    }
  }

  /// Extracts up to [maxColors] unique non-transparent colors used across the document.
  List<RgbaColor> extractDocumentColors({int maxColors = 10}) {
    final seen = <int>{};
    final result = <RgbaColor>[];

    void addIfValid(RgbaColor? c) {
      if (c == null || c.alpha == 0 || result.length >= maxColors) return;
      if (seen.add(c.value)) {
        result.add(c);
      }
    }

    void visit(Node node) {
      if (result.length >= maxColors) return;
      if (node is ShapeNode) {
        addIfValid(node.style.fill);
        addIfValid(node.style.stroke);
      } else if (node is TextNode) {
        addIfValid(node.fill);
      } else if (node is GroupNode) {
        for (final child in node.children) {
          visit(child);
        }
      }
    }

    for (final layer in document.layers) {
      visit(layer);
    }
    return result;
  }

  /// Samples the vector fill or stroke color at [docPoint] for the Eyedropper tool.
  RgbaColor? sampleColorAt(Vec2 docPoint, {double strokeTolerance = 10.0}) {
    final hit = renderedDocument.hitTest(docPoint, strokeTolerance: strokeTolerance);
    if (hit is ShapeNode) {
      return hit.style.fill ?? hit.style.stroke;
    } else if (hit is TextNode) {
      return hit.fill;
    }
    return document.background;
  }

  // --- Selection State ---
  final Set<String> _selectedNodeIds = {};
  Set<String> get selectedNodeIds => Set.unmodifiable(_selectedNodeIds);
  List<Node> get selectedNodes =>
      _selectedNodeIds.map(document.findById).whereType<Node>().toList();

  void selectNode(String id, {bool multi = false}) {
    if (!multi) _selectedNodeIds.clear();
    _selectedNodeIds.add(id);
    notifyListeners();
  }

  void selectOnly(String id) => selectNode(id, multi: false);

  void toggleNodeSelection(String id) {
    if (_selectedNodeIds.contains(id)) {
      _selectedNodeIds.remove(id);
    } else {
      _selectedNodeIds.add(id);
    }
    notifyListeners();
  }

  void clearSelection() {
    if (_selectedNodeIds.isNotEmpty) {
      _selectedNodeIds.clear();
      notifyListeners();
    }
  }

  // --- Brush / Style Settings ---
  double brushSize = 8.0;
  /// Infinite Design streamline stabilizer (0.0 = raw input, 1.0 = max stabilization).
  double penStreamline = 0.5;
  RgbaColor primaryColor = const RgbaColor(0xFF818CF8);

  void setPenStreamline(double val) {
    final clamped = val.clamp(0.0, 0.95);
    if ((penStreamline - clamped).abs() > 1e-3) {
      penStreamline = clamped;
      notifyListeners();
    }
  }

  // --- Linearity Move Workspace Mode & Rive Auto-Key ---
  WorkspaceMode _workspaceMode = WorkspaceMode.animate;
  WorkspaceMode get workspaceMode => _workspaceMode;

  void setWorkspaceMode(WorkspaceMode mode) {
    if (_workspaceMode == mode) return;
    _workspaceMode = mode;
    if (mode == WorkspaceMode.design) {
      isTimelineCollapsed = true;
    } else {
      isTimelineCollapsed = false;
      _currentTool = EditorTool.select;
    }
    notifyListeners();
  }

  /// Rive-style explicit Auto-Key recording flag.
  /// When enabled and [currentTime] > 0, transforming or recoloring any node on the canvas
  /// automatically records keyframes (and auto-pins the 0.0s rest pose on a track's first keyframe).
  bool autoKeyEnabled = true;
  void toggleAutoKey() {
    autoKeyEnabled = !autoKeyEnabled;
    notifyListeners();
  }

  /// When true, finger touch navigates/pans/zooms/selects while the stylus draws.
  bool penOnlyMode = true;

  /// Touch-friendly multi-selection toggle for tablets without hardware Shift key.
  bool multiSelectMode = false;
  void toggleMultiSelectMode() {
    multiSelectMode = !multiSelectMode;
    notifyListeners();
  }

  /// Dynamic smart alignment guides toggle.
  bool smartGuidesEnabled = true;
  List<SmartGuide> activeSmartGuides = const [];

  /// Active rubber-band marquee selection rectangle in document coordinates.
  Bounds? marqueeBounds;

  /// High-frequency notifier for active inking points, isolating canvas repaints from UI panels.
  final ValueNotifier<List<StrokeSample>> activeStrokeNotifier = ValueNotifier<List<StrokeSample>>([]);

  /// Granular high-frequency playhead notifier so 60-120Hz animation playback
  /// only repaints the canvas and timeline playhead without rebuilding Layers/Properties/AppBar.
  final ValueNotifier<double> playheadNotifier = ValueNotifier<double>(0.0);

  /// Granular playback state notifier.
  final ValueNotifier<bool> isPlayingNotifier = ValueNotifier<bool>(false);

  // --- Active Drawing Gestures ---
  final List<StrokeSample> _activeStroke = [];
  List<StrokeSample> get activeStroke => List.unmodifiable(_activeStroke);

  Vec2? shapeDragStart;
  Vec2? shapeDragCurrent;

  // --- Interactive Transform Dragging ---
  TransformMode? transformMode;
  HandleType? activeHandle;
  Vec2? transformDragStart;
  String? transformDragNodeId;
  Transform2D? transformDragInitial;
  Bounds? transformDragInitialBounds;

  // --- Path Node Direct Editing ---
  String? activeNodeEditId;
  PathPointHandle? activePathPointHandle;
  PathData? initialPathData;

  // --- Real-Time Collaboration Presence ---
  List<PeerPresence> _peerPresences = const [];
  List<PeerPresence> get peerPresences => _peerPresences;

  void updatePeerPresences(List<PeerPresence> presences) {
    _peerPresences = List.unmodifiable(presences);
    notifyListeners();
  }

  // --- Timeline & Animation Playback ---
  double _currentTime = 0.0;
  double get currentTime => _currentTime;

  bool _isPlaying = false;
  bool get isPlaying => _isPlaying;

  bool loopPlayback = true;
  bool snapToFrames = true;
  bool isTimelineCollapsed = false;

  /// When enabled, ghost silhouettes of previous and next frames render on the canvas.
  bool onionSkinEnabled = false;
  void toggleOnionSkin() {
    onionSkinEnabled = !onionSkinEnabled;
    notifyListeners();
  }

  /// Horizontal timeline zoom factor (1.0x to 8.0x).
  double timelineZoom = 1.0;
  void setTimelineZoom(double zoom) {
    final clamped = zoom.clamp(1.0, 8.0);
    if ((timelineZoom - clamped).abs() > 1e-3) {
      timelineZoom = clamped;
      notifyListeners();
    }
  }

  void toggleTimelineCollapsed() {
    isTimelineCollapsed = !isTimelineCollapsed;
    _workspaceMode = isTimelineCollapsed ? WorkspaceMode.design : WorkspaceMode.animate;
    notifyListeners();
  }

  int get currentFrame => (currentTime * document.fps).round();
  int get totalFrames => (document.duration * document.fps).round();

  double snapTime(double time) {
    if (!snapToFrames || document.fps <= 0) {
      return time.clamp(0.0, document.duration);
    }
    final frame = (time * document.fps).round();
    return (frame / document.fps).clamp(0.0, document.duration);
  }

  Ticker? _ticker;
  Duration _lastTick = Duration.zero;

  void attachTickerProvider(TickerProvider vsync) {
    _ticker?.dispose();
    _ticker = vsync.createTicker(_onTick);
  }

  /// Animation playback speed multiplier (`0.25x`, `0.5x`, `1.0x`, `2.0x`).
  double playbackSpeed = 1.0;
  static const List<double> playbackSpeedPresets = [1.0, 0.5, 0.25, 2.0];

  void setPlaybackSpeed(double speed) {
    final clamped = speed.clamp(0.1, 4.0);
    if ((playbackSpeed - clamped).abs() > 1e-3) {
      playbackSpeed = clamped;
      notifyListeners();
    }
  }

  void cyclePlaybackSpeed() {
    final idx = playbackSpeedPresets.indexWhere((s) => (s - playbackSpeed).abs() < 0.05);
    final nextIdx = (idx + 1) % playbackSpeedPresets.length;
    setPlaybackSpeed(playbackSpeedPresets[nextIdx]);
  }

  void _onTick(Duration elapsed) {
    if (!_isPlaying) return;
    if (_lastTick == Duration.zero) {
      _lastTick = elapsed;
      return;
    }

    final dt = ((elapsed - _lastTick).inMicroseconds / 1000000.0) * playbackSpeed;
    _lastTick = elapsed;

    final duration = document.duration;
    if (duration <= 0) return;

    var nextTime = _currentTime + dt;
    if (nextTime >= duration) {
      if (loopPlayback) {
        nextTime = nextTime % duration; // Loop playback
      } else {
        nextTime = duration;
        _currentTime = nextTime;
        playheadNotifier.value = nextTime;
        pause();
        return;
      }
    }
    _currentTime = nextTime;
    // Update only the isolated playheadNotifier during high-frequency ticks
    // to avoid global widget rebuilds of sidebars and toolbars at 60-120Hz!
    playheadNotifier.value = nextTime;
  }

  void play() {
    if (_isPlaying) return;
    _isPlaying = true;
    isPlayingNotifier.value = true;
    _lastTick = Duration.zero;
    _ticker?.start();
    notifyListeners();
  }

  void pause() {
    if (!_isPlaying) return;
    _isPlaying = false;
    isPlayingNotifier.value = false;
    _ticker?.stop();
    notifyListeners();
  }

  void togglePlay() {
    if (_isPlaying) {
      pause();
    } else {
      play();
    }
  }

  void seek(double time) {
    _currentTime = snapTime(time);
    playheadNotifier.value = _currentTime;
    notifyListeners();
  }

  Document? _cachedEvalSourceDoc;
  double _cachedEvalTime = -1.0;
  Document? _cachedEvalResult;

  /// Returns the document evaluated at the current animation time.
  /// Cached in O(1) per (document, _currentTime) pair so multiple UI panels
  /// reading [renderedDocument] in the same frame do not re-evaluate tracks.
  Document get renderedDocument {
    final doc = document;
    if (_currentTime == 0.0 && doc.animations.isEmpty) {
      return doc;
    }
    if (identical(_cachedEvalSourceDoc, doc) &&
        (_cachedEvalTime - _currentTime).abs() < 1e-9 &&
        _cachedEvalResult != null) {
      return _cachedEvalResult!;
    }
    final sw = Stopwatch()..start();
    final evaluated = evaluateAt(doc, _currentTime);
    sw.stop();
    lastEvalMicroseconds = sw.elapsedMicroseconds;
    _cachedEvalSourceDoc = doc;
    _cachedEvalTime = _currentTime;
    _cachedEvalResult = evaluated;
    return evaluated;
  }

  /// Returns evaluated previous and next frame documents when [onionSkinEnabled] is true.
  ({Document? prev, Document? next}) get onionSkinFrames {
    if (!onionSkinEnabled || document.animations.isEmpty || document.fps <= 0) {
      return (prev: null, next: null);
    }
    final step = 1.0 / document.fps;
    final prevTime = (_currentTime - step * 3).clamp(0.0, document.duration);
    final nextTime = (_currentTime + step * 3).clamp(0.0, document.duration);
    final prevDoc = (prevTime - _currentTime).abs() > 1e-4
        ? evaluateAt(document, prevTime)
        : null;
    final nextDoc = (nextTime - _currentTime).abs() > 1e-4
        ? evaluateAt(document, nextTime)
        : null;
    return (prev: prevDoc, next: nextDoc);
  }

  // --- Keyframe Selection & Operations ---
  SelectedKeyframe? _selectedKeyframe;
  SelectedKeyframe? get selectedKeyframe => _selectedKeyframe;

  void selectKeyframe(String nodeId, AnimProperty property, double time) {
    _selectedKeyframe = SelectedKeyframe(nodeId: nodeId, property: property, time: time);
    notifyListeners();
  }

  void clearKeyframeSelection() {
    if (_selectedKeyframe != null) {
      _selectedKeyframe = null;
      notifyListeners();
    }
  }

  Keyframe? getKeyframe(String nodeId, AnimProperty property, double time) {
    final anim = document.animations[nodeId];
    final track = anim?.tracks[property];
    if (track == null) return null;
    final idx = track.indexAt(time);
    return idx >= 0 ? track.keyframes[idx] : null;
  }

  void addKeyframeForSelected(AnimProperty property, double value, {Easing easing = Easing.easeInOut}) {
    if (_selectedNodeIds.isEmpty) return;
    for (final id in _selectedNodeIds) {
      final cmd = SetTrackCommand.setKeyframe(
        document,
        id,
        property,
        Keyframe(_currentTime, value, easing: easing),
      );
      execute(cmd, merge: false);
      selectKeyframe(id, property, _currentTime);
    }
  }

  /// Records a complete transform pose (`x`, `y`, `rotation`, `scaleX`, `scaleY`)
  /// for all selected nodes at [currentTime] in a single undoable [BatchCommand].
  void keyCurrentPoseForSelected({Easing easing = Easing.easeInOut}) {
    if (_selectedNodeIds.isEmpty) return;
    final commands = <Command>[];
    String? firstId;

    for (final id in _selectedNodeIds) {
      final node = renderedDocument.findById(id) ?? document.findById(id);
      if (node == null) continue;
      firstId ??= id;
      final t = node.transform;
      final props = <(AnimProperty, double)>[
        (AnimProperty.x, t.x),
        (AnimProperty.y, t.y),
        (AnimProperty.rotation, t.rotation),
        (AnimProperty.scaleX, t.scaleX),
        (AnimProperty.scaleY, t.scaleY),
      ];
      for (final (prop, val) in props) {
        commands.add(
          SetTrackCommand.setKeyframe(
            document,
            id,
            prop,
            Keyframe(_currentTime, val, easing: easing),
          ),
        );
      }
    }

    if (commands.isNotEmpty) {
      execute(BatchCommand('Key All Pose', commands), merge: false);
      if (firstId != null) {
        selectKeyframe(firstId, AnimProperty.x, _currentTime);
      }
    }
  }

  void setKeyframe(String nodeId, AnimProperty property, double time, double value, {Easing easing = Easing.easeInOut}) {
    if (!document.contains(nodeId)) return;
    final cmd = SetTrackCommand.setKeyframe(
      document,
      nodeId,
      property,
      Keyframe(time, value, easing: easing),
    );
    execute(cmd, merge: false);
    selectKeyframe(nodeId, property, time);
  }

  void deleteKeyframe(String nodeId, AnimProperty property, double time) {
    if (!document.contains(nodeId)) return;
    final cmd = SetTrackCommand.removeKeyframe(document, nodeId, property, time);
    execute(cmd, merge: false);
    if (_selectedKeyframe != null &&
        _selectedKeyframe!.nodeId == nodeId &&
        _selectedKeyframe!.property == property &&
        (_selectedKeyframe!.time - time).abs() < 1e-4) {
      _selectedKeyframe = null;
    }
    notifyListeners();
  }

  void moveKeyframe(String nodeId, AnimProperty property, double oldTime, double newTime, {bool merge = false}) {
    if (!document.contains(nodeId)) return;
    final targetTime = snapTime(newTime);
    if ((oldTime - targetTime).abs() < 1e-4 && !merge) return;

    final anim = document.animations[nodeId];
    final track = anim?.tracks[property];
    if (track == null) return;

    final idx = track.indexAt(oldTime);
    if (idx < 0) return;

    final existingKf = track.keyframes[idx];
    final movedKf = existingKf.copyWith(time: targetTime);

    final before = track;
    final after = track.removeAt(oldTime).upsert(movedKf);

    execute(
      SetTrackCommand(
        nodeId,
        property,
        before,
        after,
        label: 'Move Keyframe',
        mergeKey: merge ? 'move-kf-$nodeId-$property' : null,
      ),
      merge: merge,
    );

    _selectedKeyframe = SelectedKeyframe(nodeId: nodeId, property: property, time: targetTime);
    notifyListeners();
  }

  void updateKeyframeEasing(String nodeId, AnimProperty property, double time, Easing easing) {
    if (!document.contains(nodeId)) return;
    final anim = document.animations[nodeId];
    final track = anim?.tracks[property];
    if (track == null) return;

    final idx = track.indexAt(time);
    if (idx < 0) return;

    final existingKf = track.keyframes[idx];
    final updatedKf = existingKf.copyWith(easing: easing);

    final before = track;
    final after = track.upsert(updatedKf);

    execute(
      SetTrackCommand(
        nodeId,
        property,
        before,
        after,
        label: 'Change Easing',
      ),
      merge: false,
    );
    notifyListeners();
  }

  void updateKeyframeValue(String nodeId, AnimProperty property, double time, double newValue) {
    if (!document.contains(nodeId)) return;
    final anim = document.animations[nodeId];
    final track = anim?.tracks[property];
    if (track == null) return;

    final idx = track.indexAt(time);
    if (idx < 0) return;

    final existingKf = track.keyframes[idx];
    final updatedKf = existingKf.copyWith(value: newValue);

    final before = track;
    final after = track.upsert(updatedKf);

    execute(
      SetTrackCommand(
        nodeId,
        property,
        before,
        after,
        label: 'Edit Keyframe Value',
      ),
      merge: false,
    );
    notifyListeners();
  }

  void setDocumentDuration(double duration) {
    if (duration <= 0.1) return;
    execute(
      UpdateDocumentCommand(
        (doc) => doc.copyWith(duration: duration),
        label: 'Change Duration',
      ),
      merge: false,
    );
    if (_currentTime > duration) {
      seek(duration);
    }
  }

  void setDocumentFps(double fps) {
    if (fps <= 1) return;
    execute(
      UpdateDocumentCommand(
        (doc) => doc.copyWith(fps: fps),
        label: 'Change FPS',
      ),
      merge: false,
    );
  }

  void jumpToNextKeyframe() {
    final allTimes = <double>{};
    for (final anim in document.animations.values) {
      for (final t in anim.tracks.values) {
        for (final k in t.keyframes) {
          if (k.time > _currentTime + 1e-4) {
            allTimes.add(k.time);
          }
        }
      }
    }
    if (allTimes.isNotEmpty) {
      final sorted = allTimes.toList()..sort();
      seek(sorted.first);
    }
  }

  void jumpToPrevKeyframe() {
    final allTimes = <double>{};
    for (final anim in document.animations.values) {
      for (final t in anim.tracks.values) {
        for (final k in t.keyframes) {
          if (k.time < _currentTime - 1e-4) {
            allTimes.add(k.time);
          }
        }
      }
    }
    if (allTimes.isNotEmpty) {
      final sorted = allTimes.toList()..sort();
      seek(sorted.last);
    }
  }

  // --- History & Commands ---
  Document get document => _history.document;
  bool get canUndo => _history.canUndo;
  bool get canRedo => _history.canRedo;

  void undo() => _history.undo();
  void redo() => _history.redo();

  void reset(Document newDocument) {
    _idGen = IdGenerator();
    _history.reset(newDocument);
    _selectedNodeIds.clear();
    _activeStroke.clear();
    _currentTime = 0.0;
    pause();
    notifyListeners();
  }

  void execute(Command command, {bool merge = true}) {
    _history.execute(command, merge: merge);
  }

  void commitMerge() => _history.commitMerge();

  // --- Active Layer & Hierarchy ---
  String? _activeLayerId;
  String get activeLayerId {
    if (_activeLayerId != null && document.contains(_activeLayerId!)) {
      return _activeLayerId!;
    }
    if (document.layers.isNotEmpty) {
      return document.layers.first.id;
    }
    return Document.rootId;
  }

  void setActiveLayer(String layerId) {
    if (document.contains(layerId)) {
      _activeLayerId = layerId;
      notifyListeners();
    }
  }

  // --- Clipboard Actions ---
  List<Node> _clipboardNodes = [];
  List<Node> get clipboardNodes => List.unmodifiable(_clipboardNodes);
  bool get canPaste => _clipboardNodes.isNotEmpty;

  /// Unique colors extracted from document styles, fills, and background.
  List<RgbaColor> get documentColors {
    final colors = <RgbaColor>{};
    if (document.background != null) colors.add(document.background!);
    for (final n in document.walk()) {
      if (n is ShapeNode) {
        if (n.style.fill != null) colors.add(n.style.fill!);
        if (n.style.stroke != null) colors.add(n.style.stroke!);
      } else if (n is TextNode) {
        if (n.fill != null) colors.add(n.fill!);
      }
    }
    return colors.toList();
  }

  void copySelected() {
    if (_selectedNodeIds.isEmpty) return;
    _clipboardNodes = _selectedNodeIds
        .map(document.findById)
        .whereType<Node>()
        .toList();
    notifyListeners();
  }

  void cutSelected() {
    copySelected();
    deleteSelected();
  }

  void paste() {
    if (_clipboardNodes.isEmpty) return;

    final commands = <Command>[];
    final newSelectedIds = <String>{};

    for (final node in _clipboardNodes) {
      final newId = nextId();
      final curTransform = node.transform;
      final offsetTransform = curTransform.copyWith(
        x: curTransform.x + 20,
        y: curTransform.y + 20,
      );

      final duplicatedNode = _cloneNodeWithNewId(node, newId, offsetTransform);
      commands.add(AddNodeCommand(duplicatedNode, parentId: activeLayerId));
      newSelectedIds.add(newId);
    }

    execute(BatchCommand('Paste', commands), merge: false);
    _selectedNodeIds.clear();
    _selectedNodeIds.addAll(newSelectedIds);
    notifyListeners();
  }

  void duplicateSelected() {
    if (_selectedNodeIds.isEmpty) return;
    copySelected();
    paste();
  }

  void deleteSelected() {
    if (_selectedNodeIds.isEmpty) return;
    final commands = [
      for (final id in _selectedNodeIds) RemoveNodeCommand(id),
    ];
    _selectedNodeIds.clear();
    execute(BatchCommand('Delete Selected', commands), merge: false);
    notifyListeners();
  }

  void ungroupSelected() {
    if (_selectedNodeIds.isEmpty) return;
    final commands = <Command>[];
    final newlySelected = <String>{};

    for (final id in _selectedNodeIds.toList()) {
      final node = document.findById(id);
      if (node is GroupNode) {
        final loc = document.locate(id);
        if (loc == null) continue;
        final parentId = loc.parentId;
        var insertIndex = loc.index;

        commands.add(RemoveNodeCommand(id));
        for (final child in node.children) {
          commands.add(AddNodeCommand(child, parentId: parentId, index: insertIndex++));
          newlySelected.add(child.id);
        }
      }
    }

    if (commands.isNotEmpty) {
      execute(BatchCommand('Ungroup', commands), merge: false);
      _selectedNodeIds.clear();
      _selectedNodeIds.addAll(newlySelected);
      notifyListeners();
    }
  }

  Node _cloneNodeWithNewId(Node node, String newId, Transform2D newTransform) {
    if (node is RectNode) {
      return RectNode(
        id: newId,
        name: '${node.name} Copy',
        transform: newTransform,
        opacity: node.opacity,
        visible: node.visible,
        locked: node.locked,
        style: node.style,
        x: node.x,
        y: node.y,
        width: node.width,
        height: node.height,
        cornerRadius: node.cornerRadius,
      );
    } else if (node is EllipseNode) {
      return EllipseNode(
        id: newId,
        name: '${node.name} Copy',
        transform: newTransform,
        opacity: node.opacity,
        visible: node.visible,
        locked: node.locked,
        style: node.style,
        cx: node.cx,
        cy: node.cy,
        rx: node.rx,
        ry: node.ry,
      );
    } else if (node is PathNode) {
      return PathNode(
        id: newId,
        name: '${node.name} Copy',
        transform: newTransform,
        opacity: node.opacity,
        visible: node.visible,
        locked: node.locked,
        style: node.style,
        path: node.path,
        samples: node.samples,
      );
    } else if (node is TextNode) {
      return TextNode(
        id: newId,
        name: '${node.name} Copy',
        transform: newTransform,
        opacity: node.opacity,
        visible: node.visible,
        locked: node.locked,
        text: node.text,
        x: node.x,
        y: node.y,
        fontSize: node.fontSize,
        fontFamily: node.fontFamily,
        fill: node.fill,
      );
    } else if (node is GroupNode) {
      return GroupNode(
        id: newId,
        name: '${node.name} Copy',
        transform: newTransform,
        opacity: node.opacity,
        visible: node.visible,
        locked: node.locked,
        children: node.children.map((c) => _cloneNodeWithNewId(c, nextId(), c.transform)).toList(),
      );
    }
    return node.withBase(transform: newTransform);
  }

  // --- Z-Ordering Actions ---
  void bringForward([String? nodeId]) {
    final id = nodeId ?? (_selectedNodeIds.isNotEmpty ? _selectedNodeIds.first : null);
    if (id == null) return;
    final loc = document.locate(id);
    if (loc == null) return;
    final parent = document.findById(loc.parentId);
    if (parent is! GroupNode) return;
    if (loc.index < parent.children.length - 1) {
      execute(
        MoveNodeCommand(id, newParentId: loc.parentId, newIndex: loc.index + 1),
        merge: false,
      );
    }
  }

  void sendBackward([String? nodeId]) {
    final id = nodeId ?? (_selectedNodeIds.isNotEmpty ? _selectedNodeIds.first : null);
    if (id == null) return;
    final loc = document.locate(id);
    if (loc == null) return;
    if (loc.index > 0) {
      execute(
        MoveNodeCommand(id, newParentId: loc.parentId, newIndex: loc.index - 1),
        merge: false,
      );
    }
  }

  void bringToFront([String? nodeId]) {
    final id = nodeId ?? (_selectedNodeIds.isNotEmpty ? _selectedNodeIds.first : null);
    if (id == null) return;
    final loc = document.locate(id);
    if (loc == null) return;
    final parent = document.findById(loc.parentId);
    if (parent is! GroupNode) return;
    execute(
      MoveNodeCommand(id, newParentId: loc.parentId, newIndex: parent.children.length - 1),
      merge: false,
    );
  }

  void sendToBack([String? nodeId]) {
    final id = nodeId ?? (_selectedNodeIds.isNotEmpty ? _selectedNodeIds.first : null);
    if (id == null) return;
    final loc = document.locate(id);
    if (loc == null) return;
    execute(
      MoveNodeCommand(id, newParentId: loc.parentId, newIndex: 0),
      merge: false,
    );
  }

  // --- Node Property Updaters ---
  void updateNode(
    String nodeId,
    Node Function(Node) updater, {
    String label = 'Edit Property',
    String? mergeKey,
    bool merge = false,
  }) {
    if (!document.contains(nodeId)) return;
    execute(
      UpdateNodeCommand.from(
        document,
        nodeId,
        updater,
        label: label,
        mergeKey: mergeKey,
      ),
      merge: merge,
    );
  }

  /// Updates an animatable property on [nodeId], automatically recording a keyframe
  /// if [currentTime] > 0 and ([autoKeyEnabled] is true or the node already has an animation track).
  /// Also pins the node's initial rest pose at `t = 0.0s` when creating a track's very first keyframe at `t > 0`.
  void updateAnimatableProperty(
    String nodeId,
    AnimProperty property,
    double value,
    Node Function(Node) baseUpdater, {
    String label = 'Edit Property',
    String? mergeKey,
    bool merge = false,
  }) {
    if (!document.contains(nodeId)) return;
    final hasAnimations = document.animations.containsKey(nodeId);
    if (_currentTime > 0 && (autoKeyEnabled || hasAnimations)) {
      final baseNode = document.findById(nodeId);
      final existingTrack = document.animations[nodeId]?.tracks[property];
      var updatedTrack = existingTrack ?? Track(property, const []);

      if ((existingTrack == null || existingTrack.isEmpty) && baseNode != null) {
        final restVal = readProperty(baseNode, property);
        if (restVal != null) {
          updatedTrack = updatedTrack.upsert(
            Keyframe(0.0, restVal, easing: Easing.easeInOut),
          );
        }
      }

      updatedTrack = updatedTrack.upsert(
        Keyframe(_currentTime, value, easing: Easing.easeInOut),
      );

      execute(
        SetTrackCommand(
          nodeId,
          property,
          existingTrack,
          updatedTrack,
          label: label,
          mergeKey: mergeKey,
        ),
        merge: merge,
      );
      return;
    }
    updateNode(
      nodeId,
      baseUpdater,
      label: label,
      mergeKey: mergeKey,
      merge: merge,
    );
  }

  /// Vector Ink-inspired action: Converts any selected primitive [RectNode] or [EllipseNode]
  /// into an editable [PathNode] and activates [EditorTool.nodeEdit] so individual vertices can be pulled.
  void convertSelectedToPath() {
    if (_selectedNodeIds.isEmpty) return;
    final commands = <Command>[];
    for (final id in _selectedNodeIds.toList()) {
      final node = document.findById(id);
      if (node is RectNode || node is EllipseNode) {
        final shape = node as ShapeNode;
        final pathNode = PathNode(
          id: shape.id,
          name: shape.name.isNotEmpty ? '${shape.name} Path' : 'Vector Path',
          transform: shape.transform,
          opacity: shape.opacity,
          visible: shape.visible,
          locked: shape.locked,
          style: shape.style,
          path: shape.toPath(),
        );
        commands.add(UpdateNodeCommand(shape, pathNode, label: 'Convert to Path'));
      }
    }
    if (commands.isNotEmpty) {
      execute(BatchCommand('Convert to Path', commands), merge: false);
      _currentTool = EditorTool.nodeEdit;
      notifyListeners();
    }
  }

  /// Vector Ink / Linearity Curve action: Simplifies selected [PathNode] vertices using RDP decimation.
  void simplifySelectedPath({double tolerance = 1.6}) {
    if (_selectedNodeIds.isEmpty) return;
    final commands = <Command>[];
    for (final id in _selectedNodeIds) {
      final node = document.findById(id);
      if (node is PathNode) {
        final simplified = node.path.simplify(tolerance: tolerance);
        if (simplified != node.path) {
          commands.add(
            UpdateNodeCommand(
              node,
              node.copyWith(path: simplified, clearSamples: true),
              label: 'Simplify Path',
            ),
          );
        }
      }
    }
    if (commands.isNotEmpty) {
      execute(BatchCommand('Simplify Path', commands), merge: false);
    }
  }

  /// Flips selected elements horizontally or vertically around their local bounding center.
  void flipSelected({required bool horizontal}) {
    if (_selectedNodeIds.isEmpty) return;
    final commands = <Command>[];
    for (final id in _selectedNodeIds) {
      final node = document.findById(id);
      if (node == null) continue;
      final b = node.localBounds;
      final pivoted = node.transform.withOrigin(b.center);
      final flipped = horizontal
          ? pivoted.copyWith(scaleX: -pivoted.scaleX)
          : pivoted.copyWith(scaleY: -pivoted.scaleY);
      commands.add(
        UpdateNodeCommand(
          node,
          node.withBase(transform: flipped),
          label: horizontal ? 'Flip Horizontal' : 'Flip Vertical',
        ),
      );
    }
    if (commands.isNotEmpty) {
      execute(
        BatchCommand(horizontal ? 'Flip Horizontal' : 'Flip Vertical', commands),
        merge: false,
      );
    }
  }

  /// Dynamically re-fits a freehand [PathNode] that retains raw stylus [samples]
  /// with a new [newBrushSize], updating its vector outline non-destructively.
  void reStyleStrokeWidth(String nodeId, double newBrushSize, {bool merge = true}) {
    final node = document.findById(nodeId);
    if (node is! PathNode || node.samples == null || node.samples!.isEmpty) return;

    final newPath = strokeSamplesToPathData(
      node.samples!,
      size: newBrushSize.clamp(1.0, 96.0),
    );
    updateNode(
      nodeId,
      (n) => (n as PathNode).copyWith(path: newPath),
      label: 'Resize Brush Stroke',
      mergeKey: 'restyle-stroke-$nodeId',
      merge: merge,
    );
  }

  /// Aligns selected nodes relative to the artboard (if 1 node selected) or selection bounds (if 2+ selected).
  void alignSelected(AlignmentTarget target) {
    if (_selectedNodeIds.isEmpty) return;
    final nodes = selectedNodes;
    if (nodes.isEmpty) return;

    // Compute reference bounding box in document coordinates
    Bounds refBounds;
    if (nodes.length == 1) {
      refBounds = Bounds.fromLTWH(0, 0, document.width, document.height);
    } else {
      refBounds = Bounds.empty;
      for (final n in nodes) {
        final fullMatrix = concatTransforms(document.ancestry(n.id));
        refBounds = refBounds.union(n.localBounds.transformed(fullMatrix));
      }
    }
    if (refBounds.isEmpty) return;

    final commands = <Command>[];
    for (final n in nodes) {
      final fullMatrix = concatTransforms(document.ancestry(n.id));
      final worldBounds = n.localBounds.transformed(fullMatrix);
      if (worldBounds.isEmpty) continue;

      double dx = 0;
      double dy = 0;
      switch (target) {
        case AlignmentTarget.left:
          dx = refBounds.left - worldBounds.left;
        case AlignmentTarget.centerHorizontal:
          dx = refBounds.center.x - worldBounds.center.x;
        case AlignmentTarget.right:
          dx = refBounds.right - worldBounds.right;
        case AlignmentTarget.top:
          dy = refBounds.top - worldBounds.top;
        case AlignmentTarget.centerVertical:
          dy = refBounds.center.y - worldBounds.center.y;
        case AlignmentTarget.bottom:
          dy = refBounds.bottom - worldBounds.bottom;
      }

      if (dx.abs() > 1e-3 || dy.abs() > 1e-3) {
        final t = n.transform;
        commands.add(
          UpdateNodeCommand.from(
            document,
            n.id,
            (node) => node.withBase(
              transform: t.copyWith(x: t.x + dx, y: t.y + dy),
            ),
            label: 'Align',
          ),
        );
      }
    }

    if (commands.isNotEmpty) {
      execute(BatchCommand('Align Elements', commands), merge: false);
    }
  }

  // --- Marquee Rubber-Band Selection ---
  void beginMarquee(Vec2 startDocPoint) {
    _isInteractiveDragging = true;
    marqueeBounds = Bounds.fromPoints([startDocPoint, startDocPoint]);
    canvasRepaintNotifier.value++;
  }

  void updateMarquee(Vec2 startDocPoint, Vec2 currentDocPoint) {
    marqueeBounds = Bounds.fromPoints([startDocPoint, currentDocPoint]);
    canvasRepaintNotifier.value++;
  }

  void endMarquee({bool additive = false}) {
    _isInteractiveDragging = false;
    final rect = marqueeBounds;
    marqueeBounds = null;
    if (rect == null || (rect.width < 3 && rect.height < 3)) {
      notifyListeners();
      return;
    }

    final evalDoc = renderedDocument;
    if (!additive && !multiSelectMode) {
      _selectedNodeIds.clear();
    }

    for (final node in evalDoc.walk()) {
      if (node is GroupNode || !node.visible || node.locked) continue;
      final ancestry = evalDoc.ancestry(node.id);
      if (ancestry.any((a) => !a.visible || a.locked)) continue;

      final fullMatrix = concatTransforms(ancestry);
      final worldBounds = node.localBounds.transformed(fullMatrix);
      if (!worldBounds.isEmpty && rect.intersects(worldBounds)) {
        _selectedNodeIds.add(node.id);
      }
    }
    notifyListeners();
  }

  void replaceNode(Node updatedNode, {String label = 'Edit Property'}) {
    updateNode(updatedNode.id, (_) => updatedNode, label: label);
  }

  String addTextNode(Vec2 pos, {String text = 'Text', double fontSize = 24.0}) {
    final id = nextId();
    final node = TextNode(
      id: id,
      name: 'Text',
      text: text,
      x: pos.x,
      y: pos.y,
      fontSize: fontSize,
      fill: primaryColor,
    );
    execute(AddNodeCommand(node, parentId: activeLayerId), merge: false);
    selectNode(node.id);
    return id;
  }

  String insertRectangle(Vec2 p1, Vec2 p2) {
    final id = nextId();
    final w = (p2.x - p1.x).abs();
    final h = (p2.y - p1.y).abs();
    final minX = math.min(p1.x, p2.x);
    final minY = math.min(p1.y, p2.y);
    final node = RectNode(
      id: id,
      name: 'Rectangle',
      x: minX,
      y: minY,
      width: w,
      height: h,
      style: ShapeStyle(fill: primaryColor),
    );
    execute(AddNodeCommand(node, parentId: activeLayerId), merge: false);
    selectOnly(id);
    return id;
  }

  String insertEllipse(Vec2 center, Vec2 radius) {
    final id = nextId();
    final rx = (radius.x - center.x).abs();
    final ry = (radius.y - center.y).abs();
    final node = EllipseNode(
      id: id,
      name: 'Ellipse',
      cx: center.x,
      cy: center.y,
      rx: rx,
      ry: ry,
      style: ShapeStyle(fill: primaryColor),
    );
    execute(AddNodeCommand(node, parentId: activeLayerId), merge: false);
    selectOnly(id);
    return id;
  }

  void nudgeSelected(double dx, double dy) {
    if (_selectedNodeIds.isEmpty) return;
    for (final id in _selectedNodeIds) {
      final node = document.findById(id);
      if (node == null) continue;
      final cur = node.transform;
      execute(
        UpdateNodeCommand.from(
          document,
          id,
          (n) => n.withBase(
            transform: cur.copyWith(x: cur.x + dx, y: cur.y + dy),
          ),
          label: 'Nudge',
          mergeKey: 'nudge-$id',
        ),
        merge: true,
      );
    }
  }

  // --- Layer Tree Actions ---
  void addLayer({String? name}) {
    final newLayer = GroupNode(
      id: nextId(),
      name: name ?? 'Layer ${document.layers.length + 1}',
    );
    execute(AddNodeCommand(newLayer, parentId: Document.rootId), merge: false);
  }

  void toggleVisibility(String nodeId) {
    final node = document.findById(nodeId);
    if (node == null) return;
    execute(
      UpdateNodeCommand.from(
        document,
        nodeId,
        (n) => n.withBase(visible: !n.visible),
        label: 'Toggle Visibility',
      ),
      merge: false,
    );
  }

  void toggleLock(String nodeId) {
    final node = document.findById(nodeId);
    if (node == null) return;
    execute(
      UpdateNodeCommand.from(
        document,
        nodeId,
        (n) => n.withBase(locked: !n.locked),
        label: 'Toggle Lock',
      ),
      merge: false,
    );
  }

  void deleteNode(String nodeId) {
    if (!document.contains(nodeId)) return;
    _selectedNodeIds.remove(nodeId);
    execute(RemoveNodeCommand(nodeId), merge: false);
  }

  void groupSelected() {
    if (_selectedNodeIds.length < 2) return;
    final parentId = document.locate(_selectedNodeIds.first)?.parentId ?? activeLayerId;
    final nodesToGroup = _selectedNodeIds
        .map(document.findById)
        .whereType<Node>()
        .toList();

    final groupId = nextId();
    final group = GroupNode(
      id: groupId,
      name: 'Group',
      children: nodesToGroup,
    );

    final commands = <Command>[
      for (final n in nodesToGroup) RemoveNodeCommand(n.id),
      AddNodeCommand(group, parentId: parentId),
    ];

    execute(BatchCommand('Group Elements', commands), merge: false);
    _selectedNodeIds.clear();
    _selectedNodeIds.add(groupId);
    notifyListeners();
  }

  void reorderLayer(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= document.layers.length) return;
    if (newIndex > oldIndex) newIndex -= 1;
    final layer = document.layers[oldIndex];
    execute(
      MoveNodeCommand(layer.id, newParentId: Document.rootId, newIndex: newIndex),
      merge: false,
    );
  }

  /// Modern callback for [ReorderableListView] (Flutter 3.41+) where target index is already adjusted.
  void reorderLayerItem(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= document.layers.length) return;
    final layer = document.layers[oldIndex];
    execute(
      MoveNodeCommand(layer.id, newParentId: Document.rootId, newIndex: newIndex),
      merge: false,
    );
  }

  // --- Stroke Handling ---
  void beginStroke(Vec2 point, {double pressure = 0.5, double tilt = 0.0, int timeMs = 0}) {
    _activeStroke.clear();
    _activeStroke.add(StrokeSample(
      x: point.x,
      y: point.y,
      pressure: pressure,
      tilt: tilt,
      timeMs: timeMs,
    ));
    activeStrokeNotifier.value = List.of(_activeStroke);
  }

  void appendStroke(Vec2 point, {double pressure = 0.5, double tilt = 0.0, int timeMs = 0}) {
    _activeStroke.add(StrokeSample(
      x: point.x,
      y: point.y,
      pressure: pressure,
      tilt: tilt,
      timeMs: timeMs,
    ));
    activeStrokeNotifier.value = List.of(_activeStroke);
  }

  /// Cancels in-progress stroke without committing to document (e.g. palm contact rejection).
  void cancelActiveStroke() {
    _activeStroke.clear();
    activeStrokeNotifier.value = const [];
  }

  void endStroke() {
    if (_activeStroke.length < 2) {
      _activeStroke.clear();
      activeStrokeNotifier.value = const [];
      return;
    }

    final path = strokeSamplesToPathData(
      _activeStroke,
      size: brushSize,
      streamline: penStreamline,
      smoothing: (0.3 + penStreamline * 0.5).clamp(0.1, 0.9),
    );

    if (!path.isEmpty) {
      final node = PathNode(
        id: nextId(),
        name: 'Stroke',
        style: ShapeStyle(fill: primaryColor),
        path: path,
        samples: List.of(_activeStroke),
      );

      execute(AddNodeCommand(node, parentId: activeLayerId), merge: false);
    }

    _activeStroke.clear();
    activeStrokeNotifier.value = const [];
    commitMerge();
    notifyListeners();
  }

  /// Erases any stroke node that intersects or is within [radius] of [docPoint].
  /// Triggered automatically by S Pen physical eraser end or side button hold.
  bool eraseStrokesNear(Vec2 docPoint, {double radius = 16.0}) {
    final toRemove = <String>[];
    for (final node in document.walk()) {
      if (node is PathNode && node.visible && !node.locked) {
        final ancestry = document.ancestry(node.id);
        final fullMatrix = concatTransforms(ancestry);
        if (!fullMatrix.isInvertible) continue;
        final localPoint = fullMatrix.inverted().apply(docPoint);

        final hit = node.toPath().hitTestStroke(localPoint, radius) ||
            node.toPath().containsPoint(localPoint) ||
            (node.samples?.any((s) => (Vec2(s.x, s.y) - localPoint).length <= radius) ?? false);

        if (hit) {
          toRemove.add(node.id);
        }
      }
    }

    if (toRemove.isNotEmpty) {
      for (final id in toRemove) {
        _selectedNodeIds.remove(id);
        execute(
          RemoveNodeCommand(id),
          merge: true,
        );
      }
      notifyListeners();
      return true;
    }
    return false;
  }

  // --- Shape Drag Handling ---
  void beginShape(Vec2 start) {
    _isInteractiveDragging = true;
    shapeDragStart = start;
    shapeDragCurrent = start;
    canvasRepaintNotifier.value++;
  }

  void updateShape(Vec2 current) {
    if (constrainProportions && shapeDragStart != null) {
      final start = shapeDragStart!;
      final dx = current.x - start.x;
      final dy = current.y - start.y;
      final side = math.max(dx.abs(), dy.abs());
      shapeDragCurrent = Vec2(
        start.x + (dx >= 0 ? side : -side),
        start.y + (dy >= 0 ? side : -side),
      );
    } else {
      shapeDragCurrent = current;
    }
    canvasRepaintNotifier.value++;
  }

  void endShape() {
    _isInteractiveDragging = false;
    if (shapeDragStart != null && shapeDragCurrent != null) {
      final p1 = shapeDragStart!;
      final p2 = shapeDragCurrent!;
      final left = p1.x < p2.x ? p1.x : p2.x;
      final top = p1.y < p2.y ? p1.y : p2.y;
      final width = (p2.x - p1.x).abs();
      final height = (p2.y - p1.y).abs();

      if (width > 2 && height > 2) {
        Node? node;
        if (_currentTool == EditorTool.rectangle) {
          node = RectNode(
            id: nextId(),
            name: 'Rectangle',
            x: left,
            y: top,
            width: width,
            height: height,
            style: ShapeStyle(
              fill: primaryColor,
              stroke: RgbaColor.black,
              strokeWidth: 2,
            ),
          );
        } else if (_currentTool == EditorTool.ellipse) {
          node = EllipseNode(
            id: nextId(),
            name: 'Ellipse',
            cx: left + width / 2,
            cy: top + height / 2,
            rx: width / 2,
            ry: height / 2,
            style: ShapeStyle(
              fill: primaryColor,
              stroke: RgbaColor.black,
              strokeWidth: 2,
            ),
          );
        } else if (_currentTool == EditorTool.star) {
          final cx = left + width / 2;
          final cy = top + height / 2;
          final outerR = math.min(width, height) / 2;
          final innerR = outerR * 0.45;
          node = PathNode(
            id: nextId(),
            name: 'Star Badge',
            transform: Transform2D(originX: cx, originY: cy),
            path: PathData.starPolygon(
              cx: cx,
              cy: cy,
              outerRadius: outerR,
              innerRadius: innerR,
              points: 5,
            ),
            style: ShapeStyle(
              fill: primaryColor,
              stroke: const RgbaColor(0xFF0D1014),
              strokeWidth: 2,
              strokeJoin: StrokeJoin.round,
            ),
          );
        }

        if (node != null) {
          execute(AddNodeCommand(node, parentId: activeLayerId), merge: false);
          selectOnly(node.id);
        }
      }
    }

    shapeDragStart = null;
    shapeDragCurrent = null;
    commitMerge();
    notifyListeners();
  }

  // --- Path Node Direct Editing Handling ---
  void beginPathNodeDrag(String nodeId, PathPointHandle handle) {
    final node = document.findById(nodeId);
    if (node is! PathNode) return;

    _isInteractiveDragging = true;
    activeNodeEditId = nodeId;
    activePathPointHandle = handle;
    initialPathData = node.path;
  }

  void updatePathNodeDrag(Vec2 newLocalPos) {
    if (activeNodeEditId == null || activePathPointHandle == null) return;
    final node = document.findById(activeNodeEditId!);
    if (node is! PathNode) return;

    final updatedPath = PathNodeEditHelper.updatePoint(
      node.path,
      activePathPointHandle!.segmentIndex,
      activePathPointHandle!.pointType,
      newLocalPos,
    );

    execute(
      UpdatePathGeometryCommand(
        activeNodeEditId!,
        initialPathData ?? node.path,
        updatedPath,
        mergeKey: 'edit-node-$activeNodeEditId-${activePathPointHandle!.segmentIndex}',
      ),
      merge: true,
    );
  }

  void endPathNodeDrag() {
    final wasDragging = _isInteractiveDragging;
    _isInteractiveDragging = false;
    activeNodeEditId = null;
    activePathPointHandle = null;
    initialPathData = null;
    commitMerge();
    if (wasDragging) {
      onDocumentChanged?.call(document);
      notifyListeners();
    }
  }

  // --- Interactive Transform Drag Handling ---
  Node? _transformDragInitialNode;

  void beginTransformDrag(String nodeId, Vec2 startPoint, {HandleType? handle}) {
    final evalDoc = renderedDocument;
    final node = evalDoc.findById(nodeId) ?? document.findById(nodeId);
    if (node == null) return;

    _isInteractiveDragging = true;
    transformDragNodeId = nodeId;
    transformDragStart = startPoint;
    transformDragInitial = node.transform;
    transformDragInitialBounds = node.localBounds;
    _transformDragInitialNode = node;
    activeHandle = handle;
    activeSmartGuides = const [];

    if (handle == null) {
      transformMode = TransformMode.translate;
    } else if (handle == HandleType.rotation) {
      transformMode = TransformMode.rotate;
    } else {
      transformMode = TransformMode.scale;
    }
  }

  void updateTransformDrag(Vec2 currentPoint, {double snapThresholdDoc = 5.0}) {
    if (transformDragNodeId == null ||
        transformDragStart == null ||
        transformDragInitial == null) {
      return;
    }

    final initial = transformDragInitial!;
    final b = transformDragInitialBounds ?? Bounds.empty;
    Transform2D updatedTransform = initial;
    final guides = <SmartGuide>[];

    if (transformMode == TransformMode.translate) {
      var dx = currentPoint.x - transformDragStart!.x;
      var dy = currentPoint.y - transformDragStart!.y;

      if (smartGuidesEnabled && !b.isEmpty) {
        final candidateTransform = initial.copyWith(
          x: initial.x + dx,
          y: initial.y + dy,
        );
        final ancestry = document.ancestry(transformDragNodeId!);
        final parentMatrix = concatTransforms(ancestry.take(ancestry.length - 1));
        final worldBounds = b.transformed(parentMatrix * candidateTransform.toMatrix());

        // Snap to Artboard Center X / Y and Edges
        final artCenterX = document.width / 2.0;
        final artCenterY = document.height / 2.0;

        if ((worldBounds.center.x - artCenterX).abs() <= snapThresholdDoc) {
          dx += artCenterX - worldBounds.center.x;
          guides.add(SmartGuide(
            isVertical: true,
            position: artCenterX,
            start: 0,
            end: document.height,
            label: 'Center X',
          ));
        } else if (worldBounds.left.abs() <= snapThresholdDoc) {
          dx += 0 - worldBounds.left;
          guides.add(SmartGuide(
            isVertical: true,
            position: 0,
            start: 0,
            end: document.height,
          ));
        } else if ((worldBounds.right - document.width).abs() <= snapThresholdDoc) {
          dx += document.width - worldBounds.right;
          guides.add(SmartGuide(
            isVertical: true,
            position: document.width,
            start: 0,
            end: document.height,
          ));
        }

        if ((worldBounds.center.y - artCenterY).abs() <= snapThresholdDoc) {
          dy += artCenterY - worldBounds.center.y;
          guides.add(SmartGuide(
            isVertical: false,
            position: artCenterY,
            start: 0,
            end: document.width,
            label: 'Center Y',
          ));
        } else if (worldBounds.top.abs() <= snapThresholdDoc) {
          dy += 0 - worldBounds.top;
          guides.add(SmartGuide(
            isVertical: false,
            position: 0,
            start: 0,
            end: document.width,
          ));
        } else if ((worldBounds.bottom - document.height).abs() <= snapThresholdDoc) {
          dy += document.height - worldBounds.bottom;
          guides.add(SmartGuide(
            isVertical: false,
            position: document.height,
            start: 0,
            end: document.width,
          ));
        }
      }

      activeSmartGuides = guides;
      updatedTransform = initial.copyWith(
        x: initial.x + dx,
        y: initial.y + dy,
      );
    } else if (transformMode == TransformMode.rotate) {
      final ancestry = document.ancestry(transformDragNodeId!);
      final parentMatrix = concatTransforms(ancestry.take(ancestry.length - 1));
      final pivoted = initial.withOrigin(b.center);
      final centerDoc = (parentMatrix * pivoted.toMatrix()).apply(b.center);

      final angleStart = math.atan2(transformDragStart!.y - centerDoc.y, transformDragStart!.x - centerDoc.x);
      final angleCurrent = math.atan2(currentPoint.y - centerDoc.y, currentPoint.x - centerDoc.x);
      final deltaDeg = (angleCurrent - angleStart) * 180 / math.pi;
      var nextRotation = (pivoted.rotation + deltaDeg) % 360;
      if (constrainProportions) {
        nextRotation = ((nextRotation / 15.0).round() * 15.0) % 360;
      }

      updatedTransform = pivoted.copyWith(
        rotation: nextRotation,
      );
    } else if (transformMode == TransformMode.scale && activeHandle != null) {
      final ancestry = document.ancestry(transformDragNodeId!);
      final parentMatrix = concatTransforms(ancestry.take(ancestry.length - 1));
      final fullMatrix = parentMatrix * initial.toMatrix();
      final inv = fullMatrix.isInvertible ? fullMatrix.inverted() : Matrix2D.identity;
      final localStart = inv.apply(transformDragStart!);
      final localCurrent = inv.apply(currentPoint);
      final delta = localCurrent - localStart;

      final w = b.width > 0 ? b.width : 10.0;
      final h = b.height > 0 ? b.height : 10.0;

      double factorX = 1.0;
      double factorY = 1.0;
      Vec2 pivot = Vec2(initial.originX, initial.originY);

      switch (activeHandle!) {
        case HandleType.bottomRight:
          pivot = Vec2(b.left, b.top);
          factorX = (1 + delta.x / w).clamp(0.05, 20.0);
          factorY = (1 + delta.y / h).clamp(0.05, 20.0);
        case HandleType.bottomLeft:
          pivot = Vec2(b.right, b.top);
          factorX = (1 - delta.x / w).clamp(0.05, 20.0);
          factorY = (1 + delta.y / h).clamp(0.05, 20.0);
        case HandleType.topRight:
          pivot = Vec2(b.left, b.bottom);
          factorX = (1 + delta.x / w).clamp(0.05, 20.0);
          factorY = (1 - delta.y / h).clamp(0.05, 20.0);
        case HandleType.topLeft:
          pivot = Vec2(b.right, b.bottom);
          factorX = (1 - delta.x / w).clamp(0.05, 20.0);
          factorY = (1 - delta.y / h).clamp(0.05, 20.0);
        default:
          break;
      }

      if (constrainProportions) {
        final uniform = ((factorX - 1.0).abs() >= (factorY - 1.0).abs()) ? factorX : factorY;
        factorX = uniform;
        factorY = uniform;
      }

      // Use withOrigin(pivot) so shifting from center rotation pivot to corner scale pivot
      // compensates (x, y) and never jumps visually!
      final pivoted = initial.withOrigin(pivot);
      updatedTransform = pivoted.copyWith(
        scaleX: (pivoted.scaleX * factorX).clamp(0.05, 20.0),
        scaleY: (pivoted.scaleY * factorY).clamp(0.05, 20.0),
      );
    }

    final nodeId = transformDragNodeId!;
    final hasAnimations = document.animations.containsKey(nodeId);
    if (_currentTime > 0 && (autoKeyEnabled || hasAnimations)) {
      final baseNode = document.findById(nodeId);
      final existingAnim = document.animations[nodeId];
      final commands = <Command>[];

      void keyWithRestFallback(AnimProperty prop, double restVal, double curVal) {
        final existingTrack = existingAnim?.tracks[prop];
        var updatedTrack = existingTrack ?? Track(prop, const []);
        if (existingTrack == null || existingTrack.isEmpty) {
          updatedTrack = updatedTrack.upsert(
            Keyframe(0.0, restVal, easing: Easing.easeInOut),
          );
        }
        updatedTrack = updatedTrack.upsert(
          Keyframe(_currentTime, curVal, easing: Easing.easeInOut),
        );
        commands.add(
          SetTrackCommand(
            nodeId,
            prop,
            existingTrack,
            updatedTrack,
            label: 'Auto-Key $prop',
          ),
        );
      }

      final restT = baseNode?.transform ?? initial;
      if (transformMode == TransformMode.translate) {
        keyWithRestFallback(AnimProperty.x, restT.x, updatedTransform.x);
        keyWithRestFallback(AnimProperty.y, restT.y, updatedTransform.y);
      } else if (transformMode == TransformMode.rotate) {
        keyWithRestFallback(AnimProperty.rotation, restT.rotation, updatedTransform.rotation);
      } else if (transformMode == TransformMode.scale) {
        keyWithRestFallback(AnimProperty.scaleX, restT.scaleX, updatedTransform.scaleX);
        keyWithRestFallback(AnimProperty.scaleY, restT.scaleY, updatedTransform.scaleY);
      }
      if (commands.isNotEmpty) {
        execute(
          BatchCommand('Auto-Key Transform', commands),
          merge: true,
        );
        return;
      }
    }

    // For primitive RectNode / EllipseNode without active scale animations,
    // bake corner scaling directly into width/height (or rx/ry) so stroke width
    // never distorts and the Properties Inspector W/H always reflects true dimensions!
    final initNode = _transformDragInitialNode;
    if (transformMode == TransformMode.scale &&
        !hasAnimations &&
        (initNode is RectNode || initNode is EllipseNode) &&
        (initial.scaleX - 1.0).abs() < 1e-3 &&
        (initial.scaleY - 1.0).abs() < 1e-3) {
      final fx = updatedTransform.scaleX;
      final fy = updatedTransform.scaleY;
      final pivot = Vec2(updatedTransform.originX, updatedTransform.originY);

      if (initNode is RectNode) {
        final newX = pivot.x + (initNode.x - pivot.x) * fx;
        final newY = pivot.y + (initNode.y - pivot.y) * fy;
        final newW = (initNode.width * fx).clamp(2.0, 20000.0);
        final newH = (initNode.height * fy).clamp(2.0, 20000.0);
        final cleanTransform = updatedTransform.copyWith(scaleX: 1.0, scaleY: 1.0);
        execute(
          UpdateNodeCommand.from(
            document,
            nodeId,
            (n) => (n as RectNode).copyWith(
              x: newX,
              y: newY,
              width: newW,
              height: newH,
              transform: cleanTransform,
            ),
            label: 'Resize Rectangle',
            mergeKey: 'transform-$nodeId',
          ),
          merge: true,
        );
        return;
      } else if (initNode is EllipseNode) {
        final newCx = pivot.x + (initNode.cx - pivot.x) * fx;
        final newCy = pivot.y + (initNode.cy - pivot.y) * fy;
        final newRx = (initNode.rx * fx).clamp(1.0, 10000.0);
        final newRy = (initNode.ry * fy).clamp(1.0, 10000.0);
        final cleanTransform = updatedTransform.copyWith(scaleX: 1.0, scaleY: 1.0);
        execute(
          UpdateNodeCommand.from(
            document,
            nodeId,
            (n) => (n as EllipseNode).copyWith(
              cx: newCx,
              cy: newCy,
              rx: newRx,
              ry: newRy,
              transform: cleanTransform,
            ),
            label: 'Resize Ellipse',
            mergeKey: 'transform-$nodeId',
          ),
          merge: true,
        );
        return;
      }
    }

    execute(
      UpdateNodeCommand.from(
        document,
        transformDragNodeId!,
        (n) => n.withBase(transform: updatedTransform),
        label: transformMode?.name ?? 'Transform',
        mergeKey: 'transform-$transformDragNodeId',
      ),
      merge: true,
    );
  }

  void endTransformDrag() {
    final wasDragging = _isInteractiveDragging;
    _isInteractiveDragging = false;
    transformDragNodeId = null;
    transformDragStart = null;
    transformDragInitial = null;
    transformDragInitialBounds = null;
    _transformDragInitialNode = null;
    transformMode = null;
    activeHandle = null;
    activeSmartGuides = const [];
    commitMerge();
    if (wasDragging) {
      onDocumentChanged?.call(document);
      notifyListeners();
    }
  }

  @override
  void dispose() {
    activeStrokeNotifier.dispose();
    playheadNotifier.dispose();
    isPlayingNotifier.dispose();
    canvasRepaintNotifier.dispose();
    _ticker?.dispose();
    super.dispose();
  }
}

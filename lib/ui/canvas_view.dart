import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import '../core/core.dart';
import '../render/canvas_rulers_painter.dart';
import '../render/document_painter.dart';
import '../render/selection_overlay_painter.dart';
import '../render/stroke_renderer.dart';
import 'editor_controller.dart';
import 'theme/studio_theme.dart';
import 'transform_handles.dart';
import 'widgets/canvas_navigator_minimap.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_feedback.dart';

/// Interactive drawing surface supporting Stylus (pressure, tilt), touch pan/zoom,
/// screen-space selection handles, marquee rubber-band selection, smart alignment guides,
/// onion skinning, and a dynamic contextual floating action pill.
class CanvasView extends StatefulWidget {
  const CanvasView({
    super.key,
    required this.controller,
    this.overlayPadding = const EdgeInsets.all(14),
  });

  final EditorController controller;
  final EdgeInsets overlayPadding;

  @override
  State<CanvasView> createState() => _CanvasViewState();
}

class _CanvasViewState extends State<CanvasView> {
  // Canvas viewport navigation (Pan & Zoom)
  Offset _viewportOffset = Offset.zero;
  double _viewportScale = 1.0;

  // Live 120Hz-safe transform readout badge (X/Y, W×H, Rotation°) updated without setState
  final ValueNotifier<String?> _transformHudNotifier = ValueNotifier<String?>(null);

  // Live Eyedropper magnified color-sampling loupe (zero full-tree rebuilds)
  final ValueNotifier<({Offset pos, RgbaColor color})?> _eyedropperLoupeNotifier =
      ValueNotifier<({Offset pos, RgbaColor color})?>(null);

  // Allows temporarily dismissing the zoomed-in Navigator Minimap until next zoom cycle
  bool _minimapDismissed = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _fitToScreen();
    });
  }

  void _zoomAroundCenter(double factor) {
    final renderBox = context.findRenderObject() as RenderBox?;
    final newScale = (_viewportScale * factor).clamp(0.1, 10.0);
    if (renderBox == null) {
      setState(() => _viewportScale = newScale);
      return;
    }
    final pad = widget.overlayPadding;
    final center = Offset(
      pad.left + math.max(120.0, renderBox.size.width - pad.left - pad.right) / 2.0,
      pad.top + math.max(120.0, renderBox.size.height - pad.top - pad.bottom) / 2.0,
    );
    final docFocal = (center - _viewportOffset) / _viewportScale;
    setState(() {
      _viewportScale = newScale;
      _viewportOffset = center - (docFocal * newScale);
    });
  }

  void _resetZoom100() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) {
      setState(() => _viewportScale = 1.0);
      return;
    }
    final pad = widget.overlayPadding;
    final center = Offset(
      pad.left + math.max(120.0, renderBox.size.width - pad.left - pad.right) / 2.0,
      pad.top + math.max(120.0, renderBox.size.height - pad.top - pad.bottom) / 2.0,
    );
    final docFocal = (center - _viewportOffset) / _viewportScale;
    setState(() {
      _viewportScale = 1.0;
      _viewportOffset = center - docFocal;
    });
  }

  void _updateTransformHudForSelection() {
    final ids = widget.controller.selectedNodeIds;
    if (ids.isEmpty) {
      _transformHudNotifier.value = null;
      return;
    }
    final node = widget.controller.renderedDocument.findById(ids.first);
    if (node == null) {
      _transformHudNotifier.value = null;
      return;
    }
    final t = node.transform;
    final deg = t.rotation * 180.0 / math.pi;
    final b = node.localBounds;
    final w = (b.width * t.scaleX.abs()).toStringAsFixed(0);
    final h = (b.height * t.scaleY.abs()).toStringAsFixed(0);
    if (deg.abs() > 0.05) {
      _transformHudNotifier.value =
          'X ${t.translation.x.toStringAsFixed(1)} · Y ${t.translation.y.toStringAsFixed(1)}  |  $w×$h  |  ${deg.toStringAsFixed(1)}°';
    } else {
      _transformHudNotifier.value =
          'X ${t.translation.x.toStringAsFixed(1)} · Y ${t.translation.y.toStringAsFixed(1)}  |  $w×$h';
    }
  }

  void _fitToScreen() {
    final renderBox = context.findRenderObject() as RenderBox?;
    if (renderBox == null) return;
    final pad = widget.overlayPadding;
    final availW = math.max(120.0, renderBox.size.width - pad.left - pad.right);
    final availH = math.max(120.0, renderBox.size.height - pad.top - pad.bottom);
    final docW = widget.controller.document.width;
    final docH = widget.controller.document.height;
    if (docW <= 0 || docH <= 0) return;

    final scaleX = (availW - 64) / docW;
    final scaleY = (availH - 64) / docH;
    final fitScale = math.min(scaleX, scaleY).clamp(0.05, 10.0);

    final offsetX = pad.left + (availW - docW * fitScale) / 2.0;
    final offsetY = pad.top + (availH - docH * fitScale) / 2.0;

    setState(() {
      _viewportScale = fitScale;
      _viewportOffset = Offset(offsetX, offsetY);
    });
  }

  // Active pointer tracking
  int? _activeDrawingPointer;
  bool _isDrawingWithStylus = false;
  bool _isErasingWithStylus = false;
  bool _isTransformingNode = false;
  bool _isDraggingPathNode = false;
  bool _isMarqueeSelecting = false;
  Vec2? _marqueeStartDoc;
  bool _isSingleFingerPanning = false;
  Offset? _lastPanPosition;

  // Stylus hover cursor position (S Pen / Wacom proximity)
  Offset? _hoverPosition;

  // Multi-touch gestures tracking for canvas Pan & Zoom and 2/3-finger tap Undo/Redo
  final Map<int, Offset> _touchPointers = {};
  double _baseScale = 1.0;
  Offset _baseOffset = Offset.zero;
  double? _initialTouchDistance;
  Offset? _initialTouchCenter;
  DateTime? _multiTouchStartTime;
  Offset? _firstTouchStart;
  double _maxTouchTravel = 0.0;
  int _maxMultiTouchesInGesture = 0;

  // Long-press on selected element triggers context menu on touch/stylus
  Timer? _longPressTimer;
  Offset? _longPressStartGlobal;

  @override
  void dispose() {
    _longPressTimer?.cancel();
    _transformHudNotifier.dispose();
    _eyedropperLoupeNotifier.dispose();
    super.dispose();
  }

  void _updateEyedropperSample(Offset globalPos, Vec2 docPoint) {
    final sampled = widget.controller.sampleColorAt(
      docPoint,
      strokeTolerance: 12.0 / _viewportScale,
    );
    if (sampled == null) return;
    final renderBox = context.findRenderObject() as RenderBox?;
    final local = renderBox != null ? renderBox.globalToLocal(globalPos) : globalPos;
    _eyedropperLoupeNotifier.value = (pos: local, color: sampled);
  }

  void _commitEyedropperSample() {
    final sample = _eyedropperLoupeNotifier.value;
    _eyedropperLoupeNotifier.value = null;
    if (sample == null) return;
    final color = sample.color;
    widget.controller.primaryColor = color;
    for (final id in widget.controller.selectedNodeIds) {
      final node = widget.controller.document.findById(id);
      if (node is ShapeNode) {
        widget.controller.updateNode(
          id,
          (n) => (n as ShapeNode).withStyle(n.style.copyWith(fill: color)),
          label: 'Sample Fill Color',
        );
      } else if (node is TextNode) {
        widget.controller.updateNode(
          id,
          (n) => (n as TextNode).copyWith(fill: color),
          label: 'Sample Text Color',
        );
      }
    }
    StudioHaptics.impact();
    StudioToast.show(
      context,
      'Sampled ${color.toHexRgb().toUpperCase()}',
      tone: StudioToastTone.info,
      icon: Icons.colorize_rounded,
      duration: const Duration(milliseconds: 1400),
    );
    widget.controller.currentTool = widget.controller.previousTool;
  }

  Vec2 _toDocCoords(Offset globalOffset) {
    final renderBox = context.findRenderObject() as RenderBox?;
    final local = renderBox != null
        ? renderBox.globalToLocal(globalOffset)
        : globalOffset;

    final docX = (local.dx - _viewportOffset.dx) / _viewportScale;
    final docY = (local.dy - _viewportOffset.dy) / _viewportScale;
    return Vec2(docX, docY);
  }

  void _onPointerDown(PointerDownEvent event) {
    final isStylus = event.kind == PointerDeviceKind.stylus ||
        event.kind == PointerDeviceKind.invertedStylus;
    final isEraser = event.kind == PointerDeviceKind.invertedStylus ||
        (event.buttons & kPrimaryStylusButton != 0) ||
        (event.buttons & kSecondaryStylusButton != 0);

    // Check secondary button for context menu
    if (event.buttons & kSecondaryMouseButton != 0) {
      _showContextMenu(context, event.position);
      return;
    }

    // Track touch pointers for two-finger pan/zoom and tap gestures
    if (event.kind == PointerDeviceKind.touch) {
      _touchPointers[event.pointer] = event.position;
      _maxMultiTouchesInGesture = math.max(_maxMultiTouchesInGesture, _touchPointers.length);
      if (_touchPointers.length == 1) {
        _multiTouchStartTime = DateTime.now();
        _firstTouchStart = event.position;
        _maxTouchTravel = 0.0;
      }

      if (_touchPointers.length >= 2) {
        _longPressTimer?.cancel();
        if (_activeDrawingPointer != null && !_isDrawingWithStylus) {
          _cancelCurrentDrawing();
        }
        _initMultiTouch();
        return;
      }
    }

    if (_touchPointers.length >= 2) return;

    // Palm rejection: reject finger touch while drawing with stylus
    if (_isDrawingWithStylus && !isStylus) return;

    final docPoint = _toDocCoords(event.position);

    // S Pen physical eraser end or side button hold acts as stroke eraser
    if (isEraser) {
      _activeDrawingPointer = event.pointer;
      _isErasingWithStylus = true;
      widget.controller.eraseStrokesNear(docPoint, radius: widget.controller.brushSize * 1.5);
      return;
    }

    // Pen-only mode: when inking tool is active, finger touch navigates rather than draws
    if (widget.controller.penOnlyMode && event.kind == PointerDeviceKind.touch) {
      if (widget.controller.currentTool == EditorTool.pen) {
        _isSingleFingerPanning = true;
        _lastPanPosition = event.position;
        return;
      }
    }

    if (_activeDrawingPointer == null) {
      _activeDrawingPointer = event.pointer;
      _isDrawingWithStylus = isStylus;

      final pressure = event.pressureMin == event.pressureMax
          ? 0.5
          : ((event.pressure - event.pressureMin) /
                  (event.pressureMax - event.pressureMin))
              .clamp(0.05, 1.0);

      switch (widget.controller.currentTool) {
        case EditorTool.pen:
          widget.controller.beginStroke(
            docPoint,
            pressure: pressure,
            tilt: event.tilt,
            timeMs: event.timeStamp.inMilliseconds,
          );
        case EditorTool.eraser:
          widget.controller.eraseStrokesNear(docPoint, radius: widget.controller.brushSize * 1.5);
        case EditorTool.text:
          _promptInsertText(context, docPoint);
        case EditorTool.rectangle:
        case EditorTool.ellipse:
        case EditorTool.star:
          widget.controller.beginShape(docPoint);
        case EditorTool.select:
          _handleSelectionDown(docPoint, globalPos: event.position);
        case EditorTool.nodeEdit:
          _handleNodeEditDown(docPoint);
        case EditorTool.eyedropper:
          _updateEyedropperSample(event.position, docPoint);
      }
    }
  }

  void _onPointerMove(PointerMoveEvent event) {
    // Single finger pan when in pen-only mode
    if (_isSingleFingerPanning && _lastPanPosition != null) {
      final delta = event.position - _lastPanPosition!;
      _lastPanPosition = event.position;
      setState(() {
        _viewportOffset += delta;
      });
      return;
    }

    // Multi-touch Pan & Zoom handling
    if (_touchPointers.containsKey(event.pointer)) {
      if (_firstTouchStart != null) {
        final travel = (event.position - _firstTouchStart!).distance;
        if (travel > _maxTouchTravel) _maxTouchTravel = travel;
      }
      _touchPointers[event.pointer] = event.position;
      if (_touchPointers.length >= 2) {
        _updateMultiTouch();
        return;
      }
    }

    if (_longPressStartGlobal != null &&
        (event.position - _longPressStartGlobal!).distance > 10.0) {
      _longPressTimer?.cancel();
      _longPressStartGlobal = null;
    }

    if (event.pointer != _activeDrawingPointer) return;

    final docPoint = _toDocCoords(event.position);

    if (_isErasingWithStylus) {
      widget.controller.eraseStrokesNear(docPoint, radius: widget.controller.brushSize * 1.5);
      return;
    }

    final pressure = event.pressureMin == event.pressureMax
        ? 0.5
        : ((event.pressure - event.pressureMin) /
                (event.pressureMax - event.pressureMin))
            .clamp(0.05, 1.0);

    switch (widget.controller.currentTool) {
      case EditorTool.pen:
        widget.controller.appendStroke(
          docPoint,
          pressure: pressure,
          tilt: event.tilt,
          timeMs: event.timeStamp.inMilliseconds,
        );
      case EditorTool.eraser:
        widget.controller.eraseStrokesNear(docPoint, radius: widget.controller.brushSize * 1.5);
      case EditorTool.text:
        break;
      case EditorTool.rectangle:
      case EditorTool.ellipse:
      case EditorTool.star:
        widget.controller.updateShape(docPoint);
        final start = widget.controller.shapeDragStart;
        if (start != null) {
          final w = (docPoint.x - start.x).abs().toStringAsFixed(0);
          final h = (docPoint.y - start.y).abs().toStringAsFixed(0);
          _transformHudNotifier.value = 'W $w × H $h';
        }
      case EditorTool.select:
        if (_isTransformingNode) {
          widget.controller.updateTransformDrag(
            docPoint,
            snapThresholdDoc: 6.0 / _viewportScale,
          );
          _updateTransformHudForSelection();
        } else if (_isMarqueeSelecting && _marqueeStartDoc != null) {
          widget.controller.updateMarquee(_marqueeStartDoc!, docPoint);
        }
      case EditorTool.nodeEdit:
        if (_isDraggingPathNode) {
          _updatePathNodeDrag(docPoint);
        }
      case EditorTool.eyedropper:
        _updateEyedropperSample(event.position, docPoint);
    }
  }

  void _onPointerUp(PointerUpEvent event) {
    _longPressTimer?.cancel();
    _longPressStartGlobal = null;
    if (event.kind == PointerDeviceKind.touch) {
      _touchPointers.remove(event.pointer);
      if (_touchPointers.isEmpty) {
        // Multi-touch gesture tap recognition (2-finger tap = Undo, 3-finger tap = Redo)
        final durationMs = _multiTouchStartTime != null
            ? DateTime.now().difference(_multiTouchStartTime!).inMilliseconds
            : 1000;
        if (durationMs < 350 && _maxTouchTravel < 25.0) {
          if (_maxMultiTouchesInGesture == 2) {
            widget.controller.undo();
            StudioHaptics.selection();
            StudioToast.show(
              context,
              'Two-finger tap: Undo',
              tone: StudioToastTone.info,
              icon: Icons.undo_rounded,
              duration: const Duration(milliseconds: 1100),
            );
          } else if (_maxMultiTouchesInGesture == 3) {
            widget.controller.redo();
            StudioHaptics.selection();
            StudioToast.show(
              context,
              'Three-finger tap: Redo',
              tone: StudioToastTone.info,
              icon: Icons.redo_rounded,
              duration: const Duration(milliseconds: 1100),
            );
          }
        }
        _maxMultiTouchesInGesture = 0;
        _multiTouchStartTime = null;
        _firstTouchStart = null;
      }
    }

    if (_isSingleFingerPanning) {
      _isSingleFingerPanning = false;
      _lastPanPosition = null;
    }

    if (_touchPointers.length < 2) {
      _initialTouchDistance = null;
      _initialTouchCenter = null;
    }

    if (event.pointer == _activeDrawingPointer) {
      _finishPointer();
    }
  }

  void _onPointerHover(PointerHoverEvent event) {
    if (event.kind == PointerDeviceKind.stylus || event.kind == PointerDeviceKind.invertedStylus) {
      final renderBox = context.findRenderObject() as RenderBox?;
      final local = renderBox != null ? renderBox.globalToLocal(event.position) : event.position;
      setState(() {
        _hoverPosition = local;
      });
    } else if (_hoverPosition != null) {
      setState(() {
        _hoverPosition = null;
      });
    }
  }

  void _onPointerCancel(PointerCancelEvent event) {
    _longPressTimer?.cancel();
    _longPressStartGlobal = null;
    _touchPointers.remove(event.pointer);
    if (event.pointer == _activeDrawingPointer) {
      _cancelCurrentDrawing();
    }
  }

  void _initMultiTouch() {
    final pts = _touchPointers.values.toList();
    if (pts.length >= 2) {
      _initialTouchDistance = (pts[0] - pts[1]).distance;
      _initialTouchCenter = (pts[0] + pts[1]) / 2;
      _baseScale = _viewportScale;
      _baseOffset = _viewportOffset;
    }
  }

  void _updateMultiTouch() {
    final pts = _touchPointers.values.toList();
    if (pts.length < 2 || _initialTouchDistance == null || _initialTouchCenter == null) return;

    final currentDistance = (pts[0] - pts[1]).distance;
    final currentCenter = (pts[0] + pts[1]) / 2;

    setState(() {
      final scaleFactor = (currentDistance / _initialTouchDistance!).clamp(0.2, 5.0);
      final newScale = (_baseScale * scaleFactor).clamp(0.1, 10.0);

      // Keep currentCenter anchored to exact document coordinate under fingers
      final docFocalPoint = (_initialTouchCenter! - _baseOffset) / _baseScale;
      _viewportScale = newScale;
      _viewportOffset = currentCenter - (docFocalPoint * newScale);
    });
  }

  void _cancelCurrentDrawing() {
    _activeDrawingPointer = null;
    _isDrawingWithStylus = false;
    _isErasingWithStylus = false;
    _transformHudNotifier.value = null;
    _isTransformingNode = false;
    _isDraggingPathNode = false;
    _isMarqueeSelecting = false;
    _marqueeStartDoc = null;
    _transformHudNotifier.value = null;
    widget.controller.marqueeBounds = null;
    widget.controller.cancelActiveStroke();
    widget.controller.endTransformDrag();
    widget.controller.endPathNodeDrag();
  }

  void _finishPointer() {
    _activeDrawingPointer = null;
    _isDrawingWithStylus = false;
    _isErasingWithStylus = false;
    _transformHudNotifier.value = null;

    switch (widget.controller.currentTool) {
      case EditorTool.pen:
        widget.controller.endStroke();
      case EditorTool.eraser:
      case EditorTool.text:
        break;
      case EditorTool.rectangle:
      case EditorTool.ellipse:
      case EditorTool.star:
        widget.controller.endShape();
      case EditorTool.select:
        if (_isTransformingNode) {
          widget.controller.endTransformDrag();
          _isTransformingNode = false;
        } else if (_isMarqueeSelecting) {
          widget.controller.endMarquee();
          _isMarqueeSelecting = false;
          _marqueeStartDoc = null;
        }
      case EditorTool.nodeEdit:
        if (_isDraggingPathNode) {
          widget.controller.endPathNodeDrag();
          _isDraggingPathNode = false;
        }
      case EditorTool.eyedropper:
        _commitEyedropperSample();
    }
  }

  void _handleNodeEditDown(Vec2 docPoint) {
    final evalDoc = widget.controller.renderedDocument;
    for (final id in widget.controller.selectedNodeIds) {
      final node = evalDoc.findById(id);
      if (node is! PathNode) continue;

      final ancestry = evalDoc.ancestry(id);
      final fullMatrix = concatTransforms(ancestry);
      if (!fullMatrix.isInvertible) continue;

      final localPoint = fullMatrix.inverted().apply(docPoint);
      final handle = PathNodeEditHelper.hitTestHandle(
        node.path,
        localPoint,
        scale: _viewportScale,
      );

      if (handle != null) {
        _isDraggingPathNode = true;
        widget.controller.beginPathNodeDrag(id, handle);
        return;
      }
    }
  }

  void _updatePathNodeDrag(Vec2 docPoint) {
    final activeId = widget.controller.activeNodeEditId;
    if (activeId == null) return;

    final evalDoc = widget.controller.renderedDocument;
    final ancestry = evalDoc.ancestry(activeId);
    final fullMatrix = concatTransforms(ancestry);
    if (!fullMatrix.isInvertible) return;

    final localPoint = fullMatrix.inverted().apply(docPoint);
    widget.controller.updatePathNodeDrag(localPoint);
  }

  void _handleSelectionDown(Vec2 docPoint, {Offset? globalPos}) {
    final evalDoc = widget.controller.renderedDocument;

    void scheduleLongPressMenu() {
      if (globalPos == null) return;
      _longPressTimer?.cancel();
      _longPressStartGlobal = globalPos;
      _longPressTimer = Timer(const Duration(milliseconds: 520), () {
        if (!mounted || widget.controller.selectedNodeIds.isEmpty) return;
        _cancelCurrentDrawing();
        _showContextMenu(context, globalPos);
      });
    }

    // 1. Check if we hit any handle (Scale / Rotate) of an already selected node in evaluated space
    for (final id in widget.controller.selectedNodeIds) {
      final node = evalDoc.findById(id);
      if (node == null) continue;

      final ancestry = evalDoc.ancestry(id);
      final fullMatrix = concatTransforms(ancestry);
      if (!fullMatrix.isInvertible) continue;

      final localPoint = fullMatrix.inverted().apply(docPoint);
      final handle = SelectionTransformHelper.hitTestHandle(
        node.localBounds,
        localPoint,
        scale: _viewportScale,
      );

      if (handle != null) {
        _isTransformingNode = true;
        widget.controller.beginTransformDrag(id, docPoint, handle: handle);
        return;
      }
    }

    // 2. Check if we clicked inside an already-selected shape (or its expanded bounding box)
    for (final id in widget.controller.selectedNodeIds) {
      final node = evalDoc.findById(id);
      if (node != null) {
        final ancestry = evalDoc.ancestry(id);
        final fullMatrix = concatTransforms(ancestry);
        if (!fullMatrix.isInvertible) continue;
        final localPoint = fullMatrix.inverted().apply(docPoint);
        final hit = node.localBounds.inflate(8.0 / _viewportScale).containsPoint(localPoint);

        if (hit) {
          _isTransformingNode = true;
          widget.controller.beginTransformDrag(id, docPoint);
          scheduleLongPressMenu();
          return;
        }
      }
    }

    // 3. Otherwise hit-test top-most shape in the evaluated renderedDocument!
    final hit = evalDoc.hitTest(
      docPoint,
      strokeTolerance: 10.0 / _viewportScale,
    );

    if (hit != null) {
      if (widget.controller.multiSelectMode) {
        widget.controller.toggleNodeSelection(hit.id);
      } else {
        widget.controller.selectNode(hit.id);
      }
      _isTransformingNode = true;
      widget.controller.beginTransformDrag(hit.id, docPoint);
      scheduleLongPressMenu();
    } else {
      // Begin rubber-band marquee selection across empty canvas!
      if (!widget.controller.multiSelectMode) {
        widget.controller.clearSelection();
      }
      _isTransformingNode = false;
      _isMarqueeSelecting = true;
      _marqueeStartDoc = docPoint;
      widget.controller.beginMarquee(docPoint);
    }
  }

  void _showContextMenu(BuildContext context, Offset globalPos) {
    if (widget.controller.selectedNodeIds.isEmpty) return;
    final isGroup = widget.controller.selectedNodeIds.any(
      (id) => widget.controller.document.findById(id) is GroupNode,
    );
    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(globalPos.dx, globalPos.dy, globalPos.dx + 1, globalPos.dy + 1),
      items: [
        const PopupMenuItem(value: 'duplicate', child: Row(children: [Icon(Icons.copy, size: 16), SizedBox(width: 8), Text('Duplicate')])),
        const PopupMenuItem(value: 'copy', child: Row(children: [Icon(Icons.content_copy, size: 16), SizedBox(width: 8), Text('Copy')])),
        if (widget.controller.canPaste)
          const PopupMenuItem(value: 'paste', child: Row(children: [Icon(Icons.content_paste, size: 16), SizedBox(width: 8), Text('Paste')])),
        if (widget.controller.selectedNodeIds.length >= 2)
          const PopupMenuItem(value: 'group', child: Row(children: [Icon(Icons.folder, size: 16), SizedBox(width: 8), Text('Group')])),
        if (isGroup)
          const PopupMenuItem(value: 'ungroup', child: Row(children: [Icon(Icons.folder_open, size: 16), SizedBox(width: 8), Text('Ungroup')])),
        const PopupMenuItem(value: 'front', child: Row(children: [Icon(Icons.flip_to_front, size: 16), SizedBox(width: 8), Text('Bring to Front')])),
        const PopupMenuItem(value: 'back', child: Row(children: [Icon(Icons.flip_to_back, size: 16), SizedBox(width: 8), Text('Send to Back')])),
        const PopupMenuItem(
          value: 'delete',
          child: Row(
            children: [
              Icon(Icons.delete, size: 16, color: StudioTheme.dangerCrimson),
              SizedBox(width: 8),
              Text('Delete', style: TextStyle(color: StudioTheme.dangerCrimson)),
            ],
          ),
        ),
      ],
    ).then((choice) {
      if (choice == null) return;
      switch (choice) {
        case 'duplicate':
          widget.controller.duplicateSelected();
        case 'copy':
          widget.controller.copySelected();
        case 'paste':
          widget.controller.paste();
        case 'group':
          widget.controller.groupSelected();
        case 'ungroup':
          widget.controller.ungroupSelected();
        case 'front':
          for (final id in widget.controller.selectedNodeIds.toList()) {
            widget.controller.bringToFront(id);
          }
        case 'back':
          for (final id in widget.controller.selectedNodeIds.toList()) {
            widget.controller.sendToBack(id);
          }
        case 'delete':
          widget.controller.deleteSelected();
      }
    });
  }

  void _promptInsertText(BuildContext context, Vec2 docPoint) {
    final textCtrl = TextEditingController(text: 'Text');
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Add Text', style: TextStyle(color: StudioTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.bold)),
        content: TextField(
          controller: textCtrl,
          autofocus: true,
          style: const TextStyle(color: StudioTheme.textPrimary),
          decoration: const InputDecoration(labelText: 'Enter text'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: StudioTheme.accentAmber,
              foregroundColor: StudioTheme.obsidianVoid,
            ),
            onPressed: () {
              final str = textCtrl.text.trim();
              if (str.isNotEmpty) {
                widget.controller.addTextNode(docPoint, text: str);
              }
              Navigator.pop(context);
            },
            child: const Text('Insert', style: TextStyle(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final highFreqListenable = Listenable.merge([
      widget.controller.playheadNotifier,
      widget.controller.canvasRepaintNotifier,
    ]);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        return Listener(
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerUp,
          onPointerCancel: _onPointerCancel,
          onPointerHover: _onPointerHover,
          behavior: HitTestBehavior.opaque,
          child: Container(
            color: StudioTheme.obsidianVoid,
            child: Stack(
              fit: StackFit.expand,
              children: [
                // 0. Subtle Infinite Dot-Matrix Canvas Void
                RepaintBoundary(
                  child: CustomPaint(
                    painter: InfiniteDotVoidPainter(
                      viewportOffset: _viewportOffset,
                      viewportScale: _viewportScale,
                    ),
                  ),
                ),

                // 1. Zoomed & Panned Document Scene Graph + Live Freehand Stroke (Isolated RepaintBoundary)
                RepaintBoundary(
                  child: Transform(
                    transform: Matrix4.identity()
                      ..translateByDouble(_viewportOffset.dx, _viewportOffset.dy, 0.0, 1.0)
                      ..scaleByDouble(_viewportScale, _viewportScale, 1.0, 1.0),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        ListenableBuilder(
                          listenable: highFreqListenable,
                          builder: (context, _) {
                            final renderedDoc = widget.controller.renderedDocument;
                            final onion = widget.controller.onionSkinFrames;
                            return CustomPaint(
                              painter: DocumentPainter(
                                document: renderedDoc,
                                selectedNodeIds: widget.controller.selectedNodeIds,
                                isNodeEditMode:
                                    widget.controller.currentTool == EditorTool.nodeEdit,
                                peerPresences: widget.controller.peerPresences,
                                clipToArtboard: widget.controller.clipToArtboard,
                                showArtboardFrame: true,
                                showGrid: widget.controller.showGrid,
                                documentTitle: widget.controller.documentName,
                                drawSelectionHandles: false,
                                outlineViewMode: widget.controller.outlineViewMode,
                                onionPrevDocument: onion.prev,
                                onionNextDocument: onion.next,
                              ),
                            );
                          },
                        ),
                        ValueListenableBuilder<List<StrokeSample>>(
                          valueListenable: widget.controller.activeStrokeNotifier,
                          builder: (context, strokeSamples, _) {
                            if (strokeSamples.isEmpty) return const SizedBox.shrink();
                            return RepaintBoundary(
                              child: CustomPaint(
                                painter: ActiveStrokePainter(
                                  samples: strokeSamples,
                                  strokeColor: Color(widget.controller.primaryColor.value),
                                  size: widget.controller.brushSize,
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),

                // 2. Screen-Space Selection Handles, On-Canvas Motion Trajectory Paths & Smart Guides
                RepaintBoundary(
                  child: ListenableBuilder(
                    listenable: highFreqListenable,
                    builder: (context, _) {
                      return CustomPaint(
                        painter: SelectionOverlayPainter(
                          document: widget.controller.renderedDocument,
                          baseDocument: widget.controller.document,
                          showMotionPaths:
                              widget.controller.workspaceMode == WorkspaceMode.animate,
                          selectedNodeIds: widget.controller.selectedNodeIds,
                          isNodeEditMode: widget.controller.currentTool == EditorTool.nodeEdit,
                          viewportOffset: _viewportOffset,
                          viewportScale: _viewportScale,
                          smartGuides: widget.controller.activeSmartGuides,
                          marqueeBounds: widget.controller.marqueeBounds,
                        ),
                      );
                    },
                  ),
                ),

                // 2a. Sleek Top & Left Screen-Space Coordinate Rulers with Live Selection Span
                if (widget.controller.showRulers)
                  IgnorePointer(
                    child: RepaintBoundary(
                      child: ListenableBuilder(
                        listenable: highFreqListenable,
                        builder: (context, _) {
                          Bounds? selBounds;
                          if (widget.controller.selectedNodeIds.isNotEmpty) {
                            final evalDoc = widget.controller.renderedDocument;
                            for (final id in widget.controller.selectedNodeIds) {
                              final n = evalDoc.findById(id);
                              if (n == null) continue;
                              final m = concatTransforms(evalDoc.ancestry(id));
                              final wb = n.localBounds.transformed(m);
                              selBounds = selBounds == null ? wb : selBounds.union(wb);
                            }
                          }
                          return CustomPaint(
                            painter: CanvasRulersPainter(
                              viewportOffset: _viewportOffset,
                              viewportScale: _viewportScale,
                              selectionWorldBounds: selBounds,
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                // 2b. Infinite Design Precision Pen Stabilizer Pill (when Pen tool is active)
                if (widget.controller.currentTool == EditorTool.pen)
                  Positioned(
                    left: widget.overlayPadding.left,
                    top: widget.overlayPadding.top,
                    child: _buildPenStabilizerPill(),
                  ),

                // 2c. Live 120Hz FPS & Frame-Time Performance Telemetry HUD
                if (widget.controller.showPerformanceHud)
                  Positioned(
                    right: widget.overlayPadding.right,
                    top: widget.overlayPadding.top,
                    child: _LivePerformanceHudOverlay(controller: widget.controller),
                  ),

                // 2d. Affinity/Photoshop-style Zoomed-In Navigator Minimap (`>= 140%`)
                if (_viewportScale >= 1.4 && !_minimapDismissed)
                  Positioned(
                    right: widget.overlayPadding.right,
                    top: widget.overlayPadding.top +
                        (widget.controller.showPerformanceHud ? 104.0 : 0.0),
                    child: LayoutBuilder(
                      builder: (context, _) {
                        final box = context.findRenderObject() as RenderBox?;
                        final viewSize = box?.size ?? MediaQuery.sizeOf(context);
                        return CanvasNavigatorMinimap(
                          document: widget.controller.renderedDocument,
                          viewportSize: viewSize,
                          viewportOffset: _viewportOffset,
                          viewportScale: _viewportScale,
                          onPanToDocCenter: (docCenter) {
                            setState(() {
                              _viewportOffset = Offset(
                                viewSize.width / 2.0 - docCenter.dx * _viewportScale,
                                viewSize.height / 2.0 - docCenter.dy * _viewportScale,
                              );
                            });
                          },
                          onDismiss: () {
                            StudioHaptics.selection();
                            setState(() => _minimapDismissed = true);
                          },
                        );
                      },
                    ),
                  ),

                // 3. Shape Drag Preview Overlay
                ListenableBuilder(
                  listenable: widget.controller.canvasRepaintNotifier,
                  builder: (context, _) {
                    if (widget.controller.shapeDragStart == null ||
                        widget.controller.shapeDragCurrent == null) {
                      return const SizedBox.shrink();
                    }
                    return CustomPaint(
                      painter: _ShapePreviewPainter(
                        start: widget.controller.shapeDragStart!,
                        current: widget.controller.shapeDragCurrent!,
                        tool: widget.controller.currentTool,
                        color: Color(widget.controller.primaryColor.value),
                        viewportOffset: _viewportOffset,
                        viewportScale: _viewportScale,
                      ),
                    );
                  },
                ),

                // 4. Stylus Hover Cursor Preview Ring
                if (_hoverPosition != null)
                  CustomPaint(
                    painter: _StylusHoverCursorPainter(
                      position: _hoverPosition!,
                      radius: (widget.controller.brushSize * _viewportScale) / 2.0,
                      color: Color(widget.controller.primaryColor.value),
                    ),
                  ),

                // 4b. Live 120Hz Transform Readout HUD Pill (X/Y, W×H, Rotation°)
                Positioned(
                  top: widget.overlayPadding.top,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: ValueListenableBuilder<String?>(
                      valueListenable: _transformHudNotifier,
                      builder: (context, label, _) {
                        if (label == null) return const SizedBox.shrink();
                        return Center(
                          child: GlassPod(
                            borderRadius: StudioRadius.pill,
                            enableBlur: false,
                            rimColor: StudioTheme.accentCyan.withValues(alpha: 0.45),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(
                                  width: 6,
                                  height: 6,
                                  decoration: const BoxDecoration(
                                    color: StudioTheme.accentCyanBright,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  label,
                                  style: StudioText.monoSmall.copyWith(
                                    color: StudioTheme.textPrimary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),

                // 4c. Live Eyedropper Magnified Color-Sampling Loupe
                IgnorePointer(
                  child: ValueListenableBuilder<({Offset pos, RgbaColor color})?>(
                    valueListenable: _eyedropperLoupeNotifier,
                    builder: (context, sample, _) {
                      if (sample == null) return const SizedBox.shrink();
                      final uiColor = Color(sample.color.value);
                      return Stack(
                        children: [
                          Positioned(
                            left: (sample.pos.dx - 44).clamp(8.0, double.infinity),
                            top: (sample.pos.dy - 102).clamp(8.0, double.infinity),
                            child: GlassPod(
                              borderRadius: StudioRadius.pill,
                              enableBlur: false,
                              rimColor: uiColor.withValues(alpha: 0.9),
                              padding: const EdgeInsets.fromLTRB(6, 6, 10, 6),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 24,
                                    height: 24,
                                    decoration: BoxDecoration(
                                      color: uiColor,
                                      shape: BoxShape.circle,
                                      border: Border.all(color: Colors.white, width: 2.0),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    sample.color.toHexRgb().toUpperCase(),
                                    style: StudioText.monoSmall.copyWith(
                                      color: StudioTheme.textPrimary,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

                // 5. Floating Contextual Selection Action Pill (`Key Pose | To Path | Dup | ...`)
                if (widget.controller.selectedNodeIds.isNotEmpty && !_isTransformingNode)
                  Positioned(
                    left: widget.overlayPadding.left,
                    bottom: widget.overlayPadding.bottom,
                    child: _buildFloatingContextualBar(),
                  ),

                // 6. Floating Zoom, Fit & 1:1 Viewport HUD Pill
                Positioned(
                  right: widget.overlayPadding.right,
                  bottom: widget.overlayPadding.bottom,
                  child: _buildBottomRightHudPill(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildPenStabilizerPill() {
    final sizePx = widget.controller.brushSize.round();
    final smoothPct = (widget.controller.penStreamline * 100).round();

    return GlassPod(
      height: 36,
      borderRadius: 11,
      enableBlur: _activeDrawingPointer == null,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.edit_outlined, size: 14, color: StudioTheme.accentCyanBright),
          const SizedBox(width: 6),
          Text(
            'Size ${sizePx}px',
            style: const TextStyle(
              color: StudioTheme.textPrimary,
              fontSize: 11,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          _contextIconBtn(
            icon: Icons.remove,
            tooltip: 'Decrease Brush Size',
            color: StudioTheme.textSecondary,
            onTap: () {
              setState(() {
                widget.controller.brushSize = (widget.controller.brushSize - 2).clamp(1.0, 64.0);
              });
            },
          ),
          _contextIconBtn(
            icon: Icons.add,
            tooltip: 'Increase Brush Size',
            color: StudioTheme.textSecondary,
            onTap: () {
              setState(() {
                widget.controller.brushSize = (widget.controller.brushSize + 2).clamp(1.0, 64.0);
              });
            },
          ),
          const VerticalDivider(color: StudioTheme.obsidianBorder, width: 10, indent: 7, endIndent: 7),
          const Icon(Icons.gesture, size: 13, color: StudioTheme.accentAmberBright),
          const SizedBox(width: 5),
          Text(
            'Stabilizer $smoothPct%',
            style: const TextStyle(
              color: StudioTheme.textPrimary,
              fontSize: 11,
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(width: 4),
          _contextIconBtn(
            icon: Icons.remove,
            tooltip: 'Less Smoothing',
            color: StudioTheme.textSecondary,
            onTap: () => widget.controller.setPenStreamline(widget.controller.penStreamline - 0.15),
          ),
          _contextIconBtn(
            icon: Icons.add,
            tooltip: 'More Smoothing (Infinite Design Streamline)',
            color: StudioTheme.textSecondary,
            onTap: () => widget.controller.setPenStreamline(widget.controller.penStreamline + 0.15),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingContextualBar() {
    final isMulti = widget.controller.selectedNodeIds.length >= 2;
    final hasGroup = widget.controller.selectedNodeIds.any(
      (id) => widget.controller.document.findById(id) is GroupNode,
    );
    final canConvertToPath = widget.controller.selectedNodeIds.any((id) {
      final n = widget.controller.document.findById(id);
      return n is RectNode || n is EllipseNode;
    });
    final hasPathNode = widget.controller.selectedNodeIds.any(
      (id) => widget.controller.document.findById(id) is PathNode,
    );

    return GlassPod(
      height: 38,
      borderRadius: 11,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Clean Key Pose Action
          InkWell(
            onTap: () => widget.controller.keyCurrentPoseForSelected(),
            borderRadius: BorderRadius.circular(5),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.diamond, size: 11, color: StudioTheme.accentAmber),
                  SizedBox(width: 5),
                  Text(
                    'Key Pose',
                    style: TextStyle(
                      color: StudioTheme.textPrimary,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          // Vector Ink 1-Tap "To Path" conversion or "Nodes" toggle
          if (canConvertToPath) ...[
            const VerticalDivider(color: StudioTheme.obsidianBorder, width: 8, indent: 7, endIndent: 7),
            InkWell(
              onTap: widget.controller.convertSelectedToPath,
              borderRadius: BorderRadius.circular(5),
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.timeline, size: 13, color: StudioTheme.accentCyanBright),
                    SizedBox(width: 4),
                    Text(
                      'To Path',
                      style: TextStyle(
                        color: StudioTheme.accentCyanBright,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ] else if (hasPathNode) ...[
            const VerticalDivider(color: StudioTheme.obsidianBorder, width: 8, indent: 7, endIndent: 7),
            InkWell(
              onTap: () {
                widget.controller.currentTool =
                    widget.controller.currentTool == EditorTool.nodeEdit
                        ? EditorTool.select
                        : EditorTool.nodeEdit;
              },
              borderRadius: BorderRadius.circular(5),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.timeline, size: 13, color: StudioTheme.accentCyanBright),
                    const SizedBox(width: 4),
                    Text(
                      widget.controller.currentTool == EditorTool.nodeEdit ? 'Done Nodes' : 'Edit Nodes',
                      style: const TextStyle(
                        color: StudioTheme.accentCyanBright,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const VerticalDivider(color: StudioTheme.obsidianBorder, width: 8, indent: 7, endIndent: 7),
          _contextIconBtn(
            icon: Icons.flip,
            tooltip: 'Flip Horizontal',
            color: StudioTheme.textSecondary,
            onTap: () => widget.controller.flipSelected(horizontal: true),
          ),
          _contextIconBtn(
            icon: Icons.copy,
            tooltip: 'Duplicate',
            color: StudioTheme.textSecondary,
            onTap: widget.controller.duplicateSelected,
          ),
          _contextIconBtn(
            icon: Icons.arrow_upward,
            tooltip: 'Bring Forward',
            color: StudioTheme.textSecondary,
            onTap: widget.controller.bringForward,
          ),
          _contextIconBtn(
            icon: Icons.arrow_downward,
            tooltip: 'Send Backward',
            color: StudioTheme.textSecondary,
            onTap: widget.controller.sendBackward,
          ),
          if (isMulti)
            _contextIconBtn(
              icon: Icons.folder_outlined,
              tooltip: 'Group Selected',
              color: StudioTheme.accentCyanBright,
              onTap: widget.controller.groupSelected,
            ),
          if (hasGroup)
            _contextIconBtn(
              icon: Icons.folder_open_outlined,
              tooltip: 'Ungroup',
              color: StudioTheme.accentAmberBright,
              onTap: widget.controller.ungroupSelected,
            ),
          _contextIconBtn(
            icon: Icons.delete_outline,
            tooltip: 'Delete',
            color: StudioTheme.dangerCrimson,
            onTap: widget.controller.deleteSelected,
          ),
        ],
      ),
    );
  }

  Widget _contextIconBtn({
    required IconData icon,
    required String tooltip,
    required Color color,
    required VoidCallback onTap,
  }) {
    return IconButton(
      icon: Icon(icon, size: 16, color: color),
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
      onPressed: onTap,
    );
  }

  Widget _buildBottomRightHudPill() {
    return GlassPod(
      height: 38,
      borderRadius: 11,
      enableBlur: !widget.controller.isPlaying,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Zoom Percentage Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: StudioTheme.accentCyanSurface,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              '${(_viewportScale * 100).round()}%',
              style: StudioText.monoSmall.copyWith(
                color: StudioTheme.accentCyanBright,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 6),
          InkWell(
            onTap: () {
              StudioHaptics.selection();
              _fitToScreen();
            },
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                'FIT',
                style: StudioText.monoSmall.copyWith(
                  color: StudioTheme.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          InkWell(
            onTap: () {
              StudioHaptics.selection();
              _resetZoom100();
            },
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              child: Text(
                '1:1',
                style: StudioText.monoSmall.copyWith(
                  color: StudioTheme.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const VerticalDivider(color: StudioTheme.obsidianBorder, width: 10, indent: 5, endIndent: 5),
          IconButton(
            icon: const Icon(Icons.remove, size: 15, color: StudioTheme.textPrimary),
            tooltip: 'Zoom Out',
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () {
              StudioHaptics.selection();
              _zoomAroundCenter(0.8);
            },
          ),
          IconButton(
            icon: const Icon(Icons.add, size: 15, color: StudioTheme.textPrimary),
            tooltip: 'Zoom In',
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
            constraints: const BoxConstraints(minWidth: 26, minHeight: 26),
            onPressed: () {
              StudioHaptics.selection();
              _zoomAroundCenter(1.25);
            },
          ),
          const VerticalDivider(color: StudioTheme.obsidianBorder, width: 10, indent: 5, endIndent: 5),
          // E1: Wireframe / X-Ray Outline View Mode Toggle
          Tooltip(
            message: 'Outline X-Ray View (Wireframe)',
            child: InkWell(
              onTap: () {
                StudioHaptics.selection();
                widget.controller.toggleOutlineViewMode();
                StudioToast.show(
                  context,
                  widget.controller.outlineViewMode
                      ? 'Outline X-Ray View: ON'
                      : 'Outline X-Ray View: OFF',
                  tone: StudioToastTone.info,
                  icon: Icons.grid_4x4_rounded,
                  duration: const Duration(milliseconds: 1100),
                );
              },
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: widget.controller.outlineViewMode
                      ? StudioTheme.accentCyanSurface
                      : StudioTheme.obsidianElevated,
                  borderRadius: BorderRadius.circular(4),
                  border: widget.controller.outlineViewMode
                      ? Border.all(color: StudioTheme.accentCyan, width: 0.8)
                      : null,
                ),
                child: Icon(
                  Icons.grid_4x4_rounded,
                  size: 13,
                  color: widget.controller.outlineViewMode
                      ? StudioTheme.accentCyanBright
                      : StudioTheme.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          // E3: Touch-Modifier 1:1 Constrain / 15° Snap Toggle
          Tooltip(
            message: 'Constrain 1:1 Proportions & 15° Rotation Snap',
            child: InkWell(
              onTap: () {
                StudioHaptics.selection();
                widget.controller.toggleConstrainProportions();
              },
              borderRadius: BorderRadius.circular(4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                decoration: BoxDecoration(
                  color: widget.controller.constrainProportions
                      ? StudioTheme.accentCyan
                      : StudioTheme.obsidianElevated,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'LOCK',
                  style: StudioText.monoSmall.copyWith(
                    color: widget.controller.constrainProportions
                        ? StudioTheme.textPrimary
                        : StudioTheme.textSecondary,
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 5),
          // Touch Multi-Select Mode Toggle
          InkWell(
            onTap: () {
              StudioHaptics.selection();
              widget.controller.toggleMultiSelectMode();
            },
            borderRadius: BorderRadius.circular(4),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: widget.controller.multiSelectMode
                    ? StudioTheme.accentAmber
                    : StudioTheme.obsidianElevated,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                'MULTI',
                style: StudioText.monoSmall.copyWith(
                  color: widget.controller.multiSelectMode
                      ? StudioTheme.obsidianVoid
                      : StudioTheme.textSecondary,
                  fontSize: 9,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StylusHoverCursorPainter extends CustomPainter {
  _StylusHoverCursorPainter({
    required this.position,
    required this.radius,
    required this.color,
  });

  final Offset position;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fillPaint = Paint()
      ..color = color.withValues(alpha: 0.18)
      ..style = PaintingStyle.fill;
    final ringPaint = Paint()
      ..color = StudioTheme.accentCyanBright
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;

    canvas.drawCircle(position, radius, fillPaint);
    canvas.drawCircle(position, radius, ringPaint);
  }

  @override
  bool shouldRepaint(covariant _StylusHoverCursorPainter oldDelegate) {
    return oldDelegate.position != position ||
        oldDelegate.radius != radius ||
        oldDelegate.color != color;
  }
}

class _ShapePreviewPainter extends CustomPainter {
  _ShapePreviewPainter({
    required this.start,
    required this.current,
    required this.tool,
    required this.color,
    required this.viewportOffset,
    required this.viewportScale,
  });

  final Vec2 start;
  final Vec2 current;
  final EditorTool tool;
  final Color color;
  final Offset viewportOffset;
  final double viewportScale;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.translate(viewportOffset.dx, viewportOffset.dy);
    canvas.scale(viewportScale);

    final left = start.x < current.x ? start.x : current.x;
    final top = start.y < current.y ? start.y : current.y;
    final width = (current.x - start.x).abs();
    final height = (current.y - start.y).abs();

    final paint = Paint()
      ..color = color.withValues(alpha: 0.25)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = StudioTheme.accentAmber
      ..strokeWidth = 2.0 / viewportScale
      ..style = PaintingStyle.stroke;

    if (tool == EditorTool.rectangle) {
      final rect = Rect.fromLTWH(left, top, width, height);
      canvas.drawRect(rect, paint);
      canvas.drawRect(rect, strokePaint);
    } else if (tool == EditorTool.ellipse) {
      final rect = Rect.fromLTWH(left, top, width, height);
      canvas.drawOval(rect, paint);
      canvas.drawOval(rect, strokePaint);
    } else if (tool == EditorTool.star) {
      final cx = left + width / 2;
      final cy = top + height / 2;
      final outerR = math.min(width, height) / 2;
      final starData = PathData.starPolygon(
        cx: cx,
        cy: cy,
        outerRadius: outerR,
        innerRadius: outerR * 0.45,
        points: 5,
      );
      final uiPath = Path();
      for (final seg in starData.segments) {
        switch (seg) {
          case MoveTo(:final point):
            uiPath.moveTo(point.x, point.y);
          case LineTo(:final point):
            uiPath.lineTo(point.x, point.y);
          case ClosePath():
            uiPath.close();
          default:
            break;
        }
      }
      canvas.drawPath(uiPath, paint);
      canvas.drawPath(uiPath, strokePaint);
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ShapePreviewPainter oldDelegate) {
    return oldDelegate.start != start ||
        oldDelegate.current != current ||
        oldDelegate.tool != tool ||
        oldDelegate.color != color ||
        oldDelegate.viewportOffset != viewportOffset ||
        oldDelegate.viewportScale != viewportScale;
  }
}

/// Real-time 60/120Hz Framerate & Frame-Timing Telemetry HUD for tablet stress benchmarking.
///
/// Hooks [SchedulerBinding.instance.addTimingsCallback] to measure true UI build,
/// GPU rasterization, and scene-graph evaluation durations in milliseconds.
class _LivePerformanceHudOverlay extends StatefulWidget {
  const _LivePerformanceHudOverlay({required this.controller});

  final EditorController controller;

  @override
  State<_LivePerformanceHudOverlay> createState() => _LivePerformanceHudOverlayState();
}

class _LivePerformanceHudOverlayState extends State<_LivePerformanceHudOverlay> {
  double _fps = 120.0;
  double _uiBuildMs = 0.4;
  double _gpuRasterMs = 0.8;
  DateTime? _lastFrameTimestamp;
  Document? _cachedDoc;
  int _cachedNodeCount = 0;
  int _cachedTrackCount = 0;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onFrameTimings);
  }

  @override
  void dispose() {
    try {
      SchedulerBinding.instance.removeTimingsCallback(_onFrameTimings);
    } catch (_) {}
    super.dispose();
  }

  void _onFrameTimings(List<FrameTiming> timings) {
    if (!mounted || timings.isEmpty) return;
    final last = timings.last;
    final buildMs = last.buildDuration.inMicroseconds / 1000.0;
    final rasterMs = last.rasterDuration.inMicroseconds / 1000.0;
    final totalSpanMs = last.totalSpan.inMicroseconds / 1000.0;

    final now = DateTime.now();
    var measuredFps = _fps;
    if (_lastFrameTimestamp != null) {
      final deltaMs = now.difference(_lastFrameTimestamp!).inMicroseconds / 1000.0;
      if (deltaMs > 1.0 && deltaMs < 250.0) {
        final instantFps = (1000.0 / (deltaMs / timings.length)).clamp(1.0, 120.0);
        measuredFps = _fps * 0.8 + instantFps * 0.2;
      }
    } else if (totalSpanMs > 0) {
      measuredFps = (1000.0 / math.max(8.33, totalSpanMs)).clamp(1.0, 120.0);
    }
    _lastFrameTimestamp = now;

    setState(() {
      _fps = measuredFps;
      _uiBuildMs = _uiBuildMs * 0.75 + buildMs * 0.25;
      _gpuRasterMs = _gpuRasterMs * 0.75 + rasterMs * 0.25;
    });
  }

  @override
  Widget build(BuildContext context) {
    final doc = widget.controller.document;
    if (!identical(_cachedDoc, doc)) {
      _cachedDoc = doc;
      var count = 0;
      for (final n in doc.walk()) {
        if (n is! GroupNode) count++;
      }
      _cachedNodeCount = count;
      _cachedTrackCount = doc.animations.values.fold<int>(
        0,
        (sum, anim) => sum + anim.tracks.length,
      );
    }
    final nodeCount = _cachedNodeCount;
    final trackCount = _cachedTrackCount;
    final evalMs = widget.controller.lastEvalMicroseconds / 1000.0;
    final within120HzBudget = (_uiBuildMs + _gpuRasterMs) <= 8.33;

    return GlassPod(
      borderRadius: 11,
      enableBlur: false,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: within120HzBudget ? StudioTheme.successEmerald : StudioTheme.accentAmber,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${_fps.toStringAsFixed(0)} FPS  •  ${within120HzBudget ? '120Hz OK' : '60Hz'}',
                style: const TextStyle(
                  color: StudioTheme.textPrimary,
                  fontSize: 11,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              InkWell(
                onTap: widget.controller.togglePerformanceHud,
                child: const Icon(Icons.close, size: 13, color: StudioTheme.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'UI: ${_uiBuildMs.toStringAsFixed(2)}ms  |  GPU: ${_gpuRasterMs.toStringAsFixed(2)}ms  |  Eval: ${evalMs.toStringAsFixed(2)}ms',
            style: const TextStyle(
              color: StudioTheme.accentCyanBright,
              fontSize: 10,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(height: 2),
          Text(
            'Scene: $nodeCount vector nodes  •  $trackCount active tracks',
            style: const TextStyle(
              color: StudioTheme.textSecondary,
              fontSize: 10,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

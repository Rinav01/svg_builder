import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import '../config/feature_flags.dart';
import '../core/core.dart';
import '../services/collaboration/collaboration_service.dart';
import '../services/compute_isolate_service.dart';
import '../services/database/auto_save_service.dart';
import '../services/database/database.dart';
import '../services/file_storage_service.dart';
import 'canvas_view.dart';
import 'color_picker_dialog.dart';
import 'editor_controller.dart';
import 'editor_shortcuts.dart';
import 'export_studio_dialog.dart';
import 'onboarding_guide_dialog.dart';
import 'right_sidebar.dart';
import 'theme/studio_theme.dart';
import 'timeline_view.dart';
import 'tutorial/interactive_tutorial_controller.dart';
import 'tutorial/interactive_tutorial_overlay.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_feedback.dart';
import 'widgets/studio_icons.dart';
import 'widgets/stylus_slider_pod.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({
    super.key,
    this.database,
    this.initialProject,
    this.initialDocument,
    this.startWithGuidedTutorial = false,
  });

  final AppDatabase? database;
  final Project? initialProject;
  final Document? initialDocument;
  final bool startWithGuidedTutorial;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final EditorController _controller;
  late final InteractiveTutorialController _tutorialController;
  late final AppDatabase _database;
  late final AutoSaveService _autoSaveService;
  CollaborationService? _collabService;
  bool _showSidebar = true;
  bool _isFocusMode = false;

  void _toggleFocusMode() {
    StudioHaptics.selection();
    setState(() => _isFocusMode = !_isFocusMode);
    if (_isFocusMode) {
      StudioToast.show(
        context,
        'Focus Mode — tap corner pill or press Tab to restore tools',
        tone: StudioToastTone.info,
        icon: Icons.fullscreen_rounded,
      );
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _database = widget.database ?? AppDatabase();
    _autoSaveService = AutoSaveService(database: _database);

    if (widget.initialProject != null) {
      _autoSaveService.currentProjectId = widget.initialProject!.id;
      _autoSaveService.currentProjectName = widget.initialProject!.name;
      final doc = widget.initialDocument ?? ProjectFormat.decode(widget.initialProject!.jsonContent);
      _controller = EditorController(doc);
      _controller.setDocumentName(widget.initialProject!.name);
    } else if (widget.initialDocument != null) {
      _controller = EditorController(widget.initialDocument);
    } else {
      _controller = EditorController();
      _checkRestoreDraft();
    }

    _controller.attachTickerProvider(this);
    _tutorialController = InteractiveTutorialController(_controller);
    _tutorialController.initUniversalTour(forceStart: widget.startWithGuidedTutorial);

    if (FeatureFlags.enableCollaboration) {
      final randomId = 'user_${DateTime.now().millisecondsSinceEpoch % 10000}';
      _collabService = CollaborationService(
        clientId: randomId,
        displayName: 'User ${randomId.split('_').last}',
        clientColor: const RgbaColor(0xFF2196F3),
      );

      // Sync remote operations into document state
      _collabService!.onRemoteOperation.listen((op) {
        final updated = _collabService!.reconciler.apply(_controller.document, op);
        _controller.reset(updated);
      });

      // Update peer cursors/presence
      _collabService!.onPresenceUpdate.listen((peers) {
        _controller.updatePeerPresences(peers.values.toList());
      });
    }

    // Attach auto-save listener exclusively to document history changes (avoiding playback tick spam)
    _controller.onDocumentChanged = (doc) {
      _autoSaveService.scheduleAutoSave(doc);
    };
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.inactive) {
      _autoSaveService.saveImmediately(_controller.document);
    }
  }

  Future<void> _handleBack() async {
    await _autoSaveService.saveImmediately(_controller.document);
    if (mounted) {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      }
    }
  }

  Future<void> _checkRestoreDraft() async {
    try {
      final latest = await _database.getLatestDraft();
      if (latest != null && mounted) {
        final doc = await ComputeIsolateService.decodeProjectAsync(latest.jsonContent);
        if (!mounted) return;
        // If the latest saved draft has content (e.g. shapes), prompt or restore
        if (doc.layers.isNotEmpty && doc.layers.any((l) => l is GroupNode && l.children.isNotEmpty)) {
          StudioToast.show(
            context,
            'Auto-restored draft: ${latest.name}',
            tone: StudioToastTone.info,
            icon: Icons.restore_rounded,
            duration: const Duration(seconds: 3),
          );
          _controller.reset(doc);
          _controller.setDocumentName(latest.name);
          _autoSaveService.currentProjectId = latest.id;
          _autoSaveService.currentProjectName = latest.name;
        }
      }
    } catch (e) {
      debugPrint('Failed to restore draft: $e');
    }
  }

  Future<void> _promptRenameDocument() async {
    final ctrl = TextEditingController(text: _controller.documentName);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: StudioTheme.obsidianElevated,
        title: const Text('Rename Drawing', style: TextStyle(color: StudioTheme.textPrimary, fontSize: 15)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: StudioTheme.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Drawing Name',
            hintStyle: TextStyle(color: StudioTheme.textMuted),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle(color: StudioTheme.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: StudioTheme.accentCyan,
              foregroundColor: StudioTheme.obsidianVoid,
            ),
            onPressed: () => Navigator.pop(context, ctrl.text.trim()),
            child: const Text('Rename', style: TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

    if (newName != null && newName.isNotEmpty) {
      setState(() {
        _controller.setDocumentName(newName);
        _autoSaveService.currentProjectName = newName;
      });
      await _autoSaveService.saveImmediately(_controller.document);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _collabService?.dispose();
    _autoSaveService.dispose();
    if (widget.database == null) {
      _database.close();
    }
    _tutorialController.dispose();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openFile() async {
    try {
      final doc = await FileStorageService.openProjectOrSvg();
      if (doc != null && mounted) {
        _controller.reset(doc);
        StudioHaptics.impact();
        StudioToast.show(
          context,
          'Loaded document successfully',
          tone: StudioToastTone.success,
          icon: Icons.folder_open_rounded,
        );
      }
    } catch (e) {
      if (mounted) {
        StudioToast.show(context, 'Failed to load file: $e', tone: StudioToastTone.error);
      }
    }
  }

  Future<void> _saveProject() async {
    try {
      final path = await FileStorageService.saveProjectFile(_controller.document);
      if (path != null && mounted) {
        StudioHaptics.impact();
        StudioToast.show(
          context,
          'Saved project to $path',
          tone: StudioToastTone.success,
          icon: Icons.save_rounded,
        );
      }
    } catch (e) {
      if (mounted) {
        StudioToast.show(context, 'Failed to save project: $e', tone: StudioToastTone.error);
      }
    }
  }

  Future<void> _exportSvg() async {
    try {
      final path = await FileStorageService.exportSvgFile(_controller.renderedDocument);
      if (path != null && mounted) {
        StudioHaptics.impact();
        StudioToast.show(
          context,
          'Exported SVG to $path',
          tone: StudioToastTone.success,
          icon: Icons.code_rounded,
        );
      }
    } catch (e) {
      if (mounted) {
        StudioToast.show(context, 'Failed to export SVG: $e', tone: StudioToastTone.error);
      }
    }
  }

  Future<void> _exportPng() async {
    // Show resolution & background dialog
    double scale = 2.0;
    bool transparent = false;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: StudioTheme.obsidianElevated,
              title: const Text('Export PNG', style: TextStyle(color: StudioTheme.textPrimary, fontSize: 15)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Resolution Scale', style: TextStyle(color: StudioTheme.textSecondary, fontSize: 12.5)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final s in [1.0, 2.0, 4.0])
                        Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text('${s.toInt()}x (${(_controller.document.width * s).round()}×${(_controller.document.height * s).round()})'),
                            selected: scale == s,
                            selectedColor: StudioTheme.accentCyanSurface,
                            onSelected: (selected) {
                              if (selected) setDialogState(() => scale = s);
                            },
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SwitchListTile(
                    title: const Text('Transparent Background', style: TextStyle(color: StudioTheme.textPrimary, fontSize: 13)),
                    value: transparent,
                    activeThumbColor: StudioTheme.accentCyanBright,
                    contentPadding: EdgeInsets.zero,
                    onChanged: (val) => setDialogState(() => transparent = val),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Cancel', style: TextStyle(color: StudioTheme.textSecondary)),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: StudioTheme.accentAmber,
                    foregroundColor: StudioTheme.obsidianVoid,
                  ),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Export', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != true) return;

    try {
      final path = await FileStorageService.exportPngFile(
        _controller.renderedDocument,
        scale: scale,
        transparent: transparent,
      );
      if (path != null && mounted) {
        StudioHaptics.impact();
        StudioToast.show(
          context,
          'Exported PNG to $path',
          tone: StudioToastTone.success,
          icon: Icons.image_outlined,
        );
      }
    } catch (e) {
      if (mounted) {
        StudioToast.show(context, 'Failed to export PNG: $e', tone: StudioToastTone.error);
      }
    }
  }

  Future<void> _shareDocument() async {
    final choice = await showDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        backgroundColor: StudioTheme.obsidianElevated,
        title: const Text('Share Drawing', style: TextStyle(color: StudioTheme.textPrimary, fontSize: 15)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'svg'),
            child: const Row(
              children: [
                Icon(Icons.code, color: StudioTheme.accentCyanBright, size: 18),
                SizedBox(width: 12),
                Text('Share as SVG', style: TextStyle(color: StudioTheme.textPrimary)),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'png'),
            child: const Row(
              children: [
                Icon(Icons.image_outlined, color: StudioTheme.textSecondary, size: 18),
                SizedBox(width: 12),
                Text('Share as PNG (2x)', style: TextStyle(color: StudioTheme.textPrimary)),
              ],
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(context, 'lottie'),
            child: const Row(
              children: [
                Icon(Icons.animation, color: StudioTheme.accentAmberBright, size: 18),
                SizedBox(width: 12),
                Text('Share as Lottie Animation', style: TextStyle(color: StudioTheme.textPrimary)),
              ],
            ),
          ),
        ],
      ),
    );

    if (choice == null) return;

    try {
      final docName = _controller.documentName.isNotEmpty ? _controller.documentName : 'drawing';
      if (choice == 'svg') {
        final svgString = exportSvg(_controller.renderedDocument);
        final bytes = Uint8List.fromList(utf8.encode(svgString));
        await FileStorageService.shareDocumentFile(
          fileName: '$docName.svg',
          bytes: bytes,
          mimeType: 'image/svg+xml',
          subject: 'SVG Drawing: $docName',
        );
      } else if (choice == 'png') {
        final bytes = await FileStorageService.renderToPng(_controller.renderedDocument, scale: 2.0);
        await FileStorageService.shareDocumentFile(
          fileName: '$docName.png',
          bytes: bytes,
          mimeType: 'image/png',
          subject: 'PNG Image: $docName',
        );
      } else if (choice == 'lottie') {
        final lottieString = LottieExporter.export(_controller.document);
        final bytes = Uint8List.fromList(utf8.encode(lottieString));
        await FileStorageService.shareDocumentFile(
          fileName: '$docName.json',
          bytes: bytes,
          mimeType: 'application/json',
          subject: 'Lottie Animation: $docName',
        );
      }
    } catch (e) {
      if (mounted) {
        StudioToast.show(context, 'Failed to share: $e', tone: StudioToastTone.error);
      }
    }
  }

  Future<void> _exportLottie() async {
    try {
      final path = await FileStorageService.exportLottieFile(_controller.document);
      if (path != null && mounted) {
        StudioHaptics.impact();
        StudioToast.show(
          context,
          'Exported Lottie to $path',
          tone: StudioToastTone.success,
          icon: Icons.animation,
        );
      }
    } catch (e) {
      if (mounted) {
        StudioToast.show(context, 'Failed to export Lottie: $e', tone: StudioToastTone.error);
      }
    }
  }

  void _showExportDialog() {
    final svgString = exportSvg(_controller.renderedDocument);
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Exported SVG'),
        content: SizedBox(
          width: 500,
          height: 300,
          child: SingleChildScrollView(
            child: SelectableText(
              svgString,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  bool get _isTextInputFocused {
    final focus = FocusManager.instance.primaryFocus;
    if (focus == null || focus.context == null) return false;
    bool insideEditable = false;
    focus.context!.visitAncestorElements((element) {
      if (element.widget is EditableText || element.widget is TextField) {
        insideEditable = true;
        return false;
      }
      return true;
    });
    return insideEditable || focus.context!.widget is EditableText;
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: EditorShortcuts.shortcuts,
      child: Actions(
        actions: {
          UndoIntent: CallbackAction<UndoIntent>(
            onInvoke: (_) => _controller.canUndo ? _controller.undo() : null,
          ),
          RedoIntent: CallbackAction<RedoIntent>(
            onInvoke: (_) => _controller.canRedo ? _controller.redo() : null,
          ),
          SaveIntent: CallbackAction<SaveIntent>(
            onInvoke: (_) => _saveProject(),
          ),
          CopyIntent: CallbackAction<CopyIntent>(
            onInvoke: (_) => _isTextInputFocused ? null : _controller.copySelected(),
          ),
          PasteIntent: CallbackAction<PasteIntent>(
            onInvoke: (_) => _isTextInputFocused ? null : _controller.paste(),
          ),
          DuplicateIntent: CallbackAction<DuplicateIntent>(
            onInvoke: (_) => _isTextInputFocused ? null : _controller.duplicateSelected(),
          ),
          DeleteSelectedIntent: CallbackAction<DeleteSelectedIntent>(
            onInvoke: (_) => _isTextInputFocused ? null : _controller.deleteSelected(),
          ),
          GroupIntent: CallbackAction<GroupIntent>(
            onInvoke: (_) => _isTextInputFocused ? null : _controller.groupSelected(),
          ),
          SwitchToolIntent: CallbackAction<SwitchToolIntent>(
            onInvoke: (intent) {
              if (_isTextInputFocused) return null;
              final tools = [
                EditorTool.select,
                EditorTool.nodeEdit,
                EditorTool.pen,
                EditorTool.eraser,
                EditorTool.rectangle,
                EditorTool.ellipse,
                EditorTool.text,
                EditorTool.star,
                EditorTool.eyedropper,
              ];
              if (intent.toolIndex >= 0 && intent.toolIndex < tools.length) {
                _controller.currentTool = tools[intent.toolIndex];
              }
              return null;
            },
          ),
          NudgeIntent: CallbackAction<NudgeIntent>(
            onInvoke: (intent) {
              if (_isTextInputFocused) return null;
              _controller.nudgeSelected(intent.dx, intent.dy);
              return null;
            },
          ),
          ToggleFocusModeIntent: CallbackAction<ToggleFocusModeIntent>(
            onInvoke: (_) {
              if (_isTextInputFocused) return null;
              _toggleFocusMode();
              return null;
            },
          ),
        },
        child: Focus(
          autofocus: true,
          child: PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, _) {
              if (!didPop) _handleBack();
            },
            child: Scaffold(
              backgroundColor: StudioTheme.obsidianVoid,
              body: SafeArea(
                child: ListenableBuilder(
                  listenable: _controller,
                  builder: (context, _) {
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final isPortraitOrNarrow = constraints.maxWidth < 860;
                        final timelineBottomSpace = _controller.isTimelineCollapsed ? 66.0 : 236.0;

                        if (isPortraitOrNarrow) {
                          final portraitOverlayPad = _isFocusMode
                              ? const EdgeInsets.all(14)
                              : EdgeInsets.fromLTRB(
                                  14,
                                  118,
                                  14,
                                  _showSidebar ? 260 : timelineBottomSpace,
                                );
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              // 1. Full-Bleed Vector Canvas
                              CanvasView(
                                controller: _controller,
                                overlayPadding: portraitOverlayPad,
                              ),
                              InteractiveTutorialOverlay(
                                tutorialController: _tutorialController,
                                onExportLottie: _exportLottie,
                              ),

                              // 2. Floating Top Header Island
                              Positioned(
                                top: 8,
                                left: 10,
                                right: 10,
                                child: _animatedChromePod(
                                  visible: !_isFocusMode,
                                  hiddenOffset: const Offset(0, -1.2),
                                  child: _buildFloatingTopHeaderBar(),
                                ),
                              ),

                              // 3. Floating Horizontal Tool Ribbon Pod
                              Positioned(
                                top: 62,
                                left: 10,
                                right: 10,
                                child: _animatedChromePod(
                                  visible: !_isFocusMode,
                                  hiddenOffset: const Offset(0, -1.2),
                                  child: _buildHorizontalToolRibbon(),
                                ),
                              ),

                              // 4. Floating Inspector Drawer Sheet (above Timeline when open)
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: timelineBottomSpace,
                                height: 240,
                                child: _animatedChromePod(
                                  visible: _showSidebar && !_isFocusMode,
                                  hiddenOffset: const Offset(0, 0.35),
                                  child: RightSidebar(
                                    controller: _controller,
                                    width: double.infinity,
                                    onClose: () => setState(() => _showSidebar = false),
                                  ),
                                ),
                              ),

                              // 5. Floating Bottom Timeline Dope-Sheet Island
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: 8,
                                child: _animatedChromePod(
                                  visible: !_isFocusMode,
                                  hiddenOffset: const Offset(0, 1.2),
                                  child: TimelineView(controller: _controller),
                                ),
                              ),

                              // 6. Focus Mode Exit Floating Pill
                              if (_isFocusMode)
                                Positioned(
                                  top: 12,
                                  right: 12,
                                  child: _buildFocusModeExitPill(),
                                ),
                            ],
                          );
                        }

                        // Tablet Landscape Full-Bleed Canvas + Floating Island Pods (`>= 860dp`, e.g. TB336FU 2560x1600)
                        final rulerPad = _controller.showRulers ? StudioSize.rulerThickness : 0.0;
                        final landscapeOverlayPad = _isFocusMode
                            ? EdgeInsets.fromLTRB(18 + rulerPad, 18 + rulerPad, 18, 18)
                            : EdgeInsets.fromLTRB(
                                84 + rulerPad,
                                74 + rulerPad,
                                _showSidebar ? StudioSize.inspectorWidth + 28 : 18,
                                timelineBottomSpace,
                              );

                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            // 1. 100% Full-Bleed Infinite Vector Canvas
                            CanvasView(
                              controller: _controller,
                              overlayPadding: landscapeOverlayPad,
                            ),

                            // 2. Guided Tutorial Floating Coach Pill
                            InteractiveTutorialOverlay(
                              tutorialController: _tutorialController,
                              onExportLottie: _exportLottie,
                            ),

                            // 3. Floating Top Studio Island Header Bar
                            Positioned(
                              top: 10 + rulerPad,
                              left: 12 + rulerPad,
                              right: 12,
                              child: _animatedChromePod(
                                visible: !_isFocusMode,
                                hiddenOffset: const Offset(0, -1.2),
                                child: _buildFloatingTopHeaderBar(),
                              ),
                            ),

                            // 4. Floating Left Stylus Tool Capsule Pod
                            Positioned(
                              top: 72 + rulerPad,
                              left: 12 + rulerPad,
                              bottom: timelineBottomSpace,
                              child: _animatedChromePod(
                                visible: !_isFocusMode,
                                hiddenOffset: const Offset(-1.2, 0),
                                child: _buildToolPalette(),
                              ),
                            ),

                            // 4b. Procreate-Style Vertical Brush Size & Opacity Thumb Sliders (E2)
                            Positioned(
                              top: 132 + rulerPad,
                              left: 12 + rulerPad + StudioSize.toolDockWidth + 10,
                              child: _animatedChromePod(
                                visible: !_isFocusMode &&
                                    (_controller.currentTool == EditorTool.pen ||
                                        _controller.currentTool == EditorTool.eraser),
                                hiddenOffset: const Offset(-0.6, 0),
                                child: StylusSliderPod(controller: _controller),
                              ),
                            ),

                            // 5. Floating Right Inspector Card Pod
                            Positioned(
                              top: 72 + rulerPad,
                              right: 12,
                              bottom: timelineBottomSpace,
                              child: _animatedChromePod(
                                visible: _showSidebar && !_isFocusMode,
                                hiddenOffset: const Offset(1.15, 0),
                                child: RightSidebar(
                                  controller: _controller,
                                  width: StudioSize.inspectorWidth,
                                  onClose: () => setState(() => _showSidebar = false),
                                ),
                              ),
                            ),

                            // 6. Floating Bottom Timeline Dope-Sheet Pod
                            Positioned(
                              left: 12 + rulerPad,
                              right: 12,
                              bottom: 10,
                              child: _animatedChromePod(
                                visible: !_isFocusMode,
                                hiddenOffset: const Offset(0, 1.2),
                                child: TimelineView(controller: _controller),
                              ),
                            ),

                            // 7. Focus Mode Exit Floating Pill
                            if (_isFocusMode)
                              Positioned(
                                top: 14 + rulerPad,
                                right: 14,
                                child: _buildFocusModeExitPill(),
                              ),
                          ],
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFloatingTopHeaderBar() {
    final highLoadPlaying =
        _controller.isPlaying && _controller.document.animations.length > 80;

    return GlassPod(
      height: StudioSize.topBarHeight,
      borderRadius: StudioRadius.island,
      enableBlur: !highLoadPlaying,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      child: Row(
        children: [
          // Left: Back & Clean Document Identity Pill
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 15, color: StudioTheme.textSecondary),
            tooltip: 'Back to Projects',
            visualDensity: VisualDensity.compact,
            onPressed: _handleBack,
          ),
          Flexible(
            child: InkWell(
              onTap: _promptRenameDocument,
              borderRadius: BorderRadius.circular(StudioRadius.control),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: StudioTheme.glassElevatedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.control),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const StudioIcon(
                      StudioIconType.brandMark,
                      size: 15,
                      color: StudioTheme.accentCyanBright,
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        _controller.documentName,
                        style: StudioText.body.copyWith(fontWeight: FontWeight.w600),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          // Auto-Save Status Dot
          ValueListenableBuilder<AutoSaveStatus>(
            valueListenable: _autoSaveService.statusNotifier,
            builder: (context, status, _) {
              if (status == AutoSaveStatus.idle) return const SizedBox.shrink();
              final (label, color) = switch (status) {
                AutoSaveStatus.saving => ('Saving', StudioTheme.accentAmber),
                AutoSaveStatus.saved => ('Saved', StudioTheme.successEmerald),
                AutoSaveStatus.error => ('Error', StudioTheme.dangerCrimson),
                AutoSaveStatus.idle => ('', StudioTheme.textMuted),
              };
              return Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: StudioTheme.obsidianVoid,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      label,
                      style: const TextStyle(
                        color: StudioTheme.textMuted,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          const Spacer(),

          // Center: Linearity Move Segmented Workspace Mode Switcher (`Design` | `Animate`)
          Container(
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: StudioTheme.obsidianVoid,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _workspaceModeSegment(
                  label: 'Design',
                  icon: Icons.draw_outlined,
                  isActive: _controller.workspaceMode == WorkspaceMode.design,
                  onTap: () => _controller.setWorkspaceMode(WorkspaceMode.design),
                ),
                _workspaceModeSegment(
                  label: 'Animate',
                  icon: Icons.movie_filter_outlined,
                  isActive: _controller.workspaceMode == WorkspaceMode.animate,
                  showRecDot: _controller.workspaceMode == WorkspaceMode.animate &&
                      _controller.autoKeyEnabled,
                  onTap: () => _controller.setWorkspaceMode(WorkspaceMode.animate),
                ),
              ],
            ),
          ),

          const Spacer(),

          // Right: Undo/Redo Pill Cluster + Guide + Export Split Pill + Inspector Toggle
          Container(
            decoration: BoxDecoration(
              color: StudioTheme.obsidianElevated,
              borderRadius: BorderRadius.circular(9),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.undo_rounded, size: 17),
                  tooltip: 'Undo (Ctrl+Z / 2-finger tap)',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: _controller.canUndo ? _controller.undo : null,
                ),
                IconButton(
                  icon: const Icon(Icons.redo_rounded, size: 17),
                  tooltip: 'Redo (Ctrl+Y / 3-finger tap)',
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                  padding: EdgeInsets.zero,
                  onPressed: _controller.canRedo ? _controller.redo : null,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Dedicated "Take Guided Tour" Replay Button (Universal Tour Flag)
          ListenableBuilder(
            listenable: _tutorialController,
            builder: (context, _) {
              final active = _tutorialController.isActive;
              return Tooltip(
                message: active
                    ? 'Dismiss Guided Tour'
                    : 'Take Interactive 6-Step Guided Tour Again',
                child: InkWell(
                  onTap: () {
                    if (active) {
                      _tutorialController.closeTutorial();
                    } else {
                      _tutorialController.restartTourExplicitly();
                    }
                  },
                  borderRadius: BorderRadius.circular(9),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: active ? StudioTheme.accentAmberSurface : StudioTheme.glassElevatedFill,
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: active ? StudioTheme.accentAmber : StudioTheme.glassRimSubtle,
                        width: 0.8,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          active ? Icons.explore : Icons.explore_outlined,
                          size: 14,
                          color: active ? StudioTheme.accentAmberBright : StudioTheme.accentCyanBright,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          active ? 'Tour Active' : 'Take Tour',
                          style: TextStyle(
                            color: active ? StudioTheme.accentAmberBright : StudioTheme.textPrimary,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),

          // Export Studio Split Button Pill
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              InkWell(
                onTap: () => ExportStudioDialog.show(context, controller: _controller),
                borderRadius: const BorderRadius.horizontal(left: Radius.circular(9)),
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: const BoxDecoration(
                    color: StudioTheme.accentAmber,
                    borderRadius: BorderRadius.horizontal(left: Radius.circular(9)),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.bolt_rounded, size: 15, color: StudioTheme.obsidianVoid),
                      SizedBox(width: 4),
                      Text(
                        'Export',
                        style: TextStyle(
                          color: StudioTheme.obsidianVoid,
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 1),
              PopupMenuButton<String>(
                tooltip: 'File & Quick Export Options',
                constraints: const BoxConstraints(minWidth: 260, maxWidth: 340),
                onSelected: (val) {
                  switch (val) {
                    case 'export_studio':
                      ExportStudioDialog.show(context, controller: _controller);
                    case 'lottie_file':
                      _exportLottie();
                    case 'svg_file':
                      _exportSvg();
                    case 'png_file':
                      _exportPng();
                    case 'share':
                      _shareDocument();
                    case 'save_project':
                      _saveProject();
                    case 'open_file':
                      _openFile();
                    case 'svg_code':
                      _showExportDialog();
                    case 'perf_hud':
                      _controller.togglePerformanceHud();
                    case 'stress_benchmark':
                      final stressDoc = SampleProjectsCatalog.buildStressTestDocument(nodeCount: 250);
                      _controller.reset(stressDoc);
                      _controller.setDocumentName('120Hz Stress Benchmark (250 Nodes)');
                      if (!_controller.showPerformanceHud) {
                        _controller.togglePerformanceHud();
                      }
                      _controller.play();
                    case 'complex_rig_benchmark':
                      final complexDoc = SampleProjectsCatalog.buildComplexElementsStressDocument();
                      _controller.reset(complexDoc);
                      _controller.setDocumentName('Complex Vector Rig (6,000+ Segs)');
                      if (!_controller.showPerformanceHud) {
                        _controller.togglePerformanceHud();
                      }
                      _controller.play();
                    case 'gestures_guide':
                      OnboardingGuideDialog.show(context);
                  }
                },
                child: Container(
                  height: 32,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: const BoxDecoration(
                    color: StudioTheme.accentAmber,
                    borderRadius: BorderRadius.horizontal(right: Radius.circular(9)),
                  ),
                  child: const Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: StudioTheme.obsidianVoid),
                ),
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'export_studio',
                    child: Row(
                      children: [
                        Icon(Icons.bolt, size: 16, color: StudioTheme.accentAmberBright),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Open Export Studio (Live Preview)...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'lottie_file',
                    child: Row(
                      children: [
                        Icon(Icons.animation, size: 16, color: StudioTheme.accentAmberBright),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Quick Export Lottie (.json)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'svg_file',
                    child: Row(
                      children: [
                        Icon(Icons.code, size: 16, color: StudioTheme.accentCyanBright),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Quick Export Vector SVG (.svg)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'png_file',
                    child: Row(
                      children: [
                        Icon(Icons.image_outlined, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Quick Export PNG (1x / 2x / 4x)...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'share',
                    child: Row(
                      children: [
                        Icon(Icons.ios_share, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Share Drawing...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'save_project',
                    child: Row(
                      children: [
                        Icon(Icons.save_outlined, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Save Project (.svgb)',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'open_file',
                    child: Row(
                      children: [
                        Icon(Icons.folder_open, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Open File...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'svg_code',
                    child: Row(
                      children: [
                        Icon(Icons.data_object, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Inspect SVG Code',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(
                    value: 'perf_hud',
                    child: Row(
                      children: [
                        Icon(Icons.speed, size: 16, color: StudioTheme.accentCyanBright),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Toggle 120Hz FPS Telemetry HUD',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'stress_benchmark',
                    child: Row(
                      children: [
                        Icon(Icons.memory, size: 16, color: StudioTheme.accentAmberBright),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Run 250-Node 120Hz Stress Benchmark',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'complex_rig_benchmark',
                    child: Row(
                      children: [
                        Icon(Icons.hub_outlined, size: 16, color: StudioTheme.accentCyanBright),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Run Complex Vector Rig Benchmark',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'gestures_guide',
                    child: Row(
                      children: [
                        Icon(Icons.help_outline, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Flexible(
                          child: Text(
                            'Studio Shortcuts & Gestures',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(width: 6),

          // Zen / Focus Canvas Mode Toggle Button
          Tooltip(
            message: 'Focus Mode (Tab)',
            child: InkWell(
              onTap: _toggleFocusMode,
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _isFocusMode ? StudioTheme.accentCyanSurface : StudioTheme.obsidianElevated,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.fullscreen_rounded,
                  size: 16,
                  color: _isFocusMode ? StudioTheme.accentCyanBright : StudioTheme.textSecondary,
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),

          // Inspector Toggle Pill Button
          Tooltip(
            message: _showSidebar ? 'Hide Inspector' : 'Show Inspector',
            child: InkWell(
              onTap: () {
                StudioHaptics.selection();
                setState(() => _showSidebar = !_showSidebar);
              },
              borderRadius: BorderRadius.circular(9),
              child: Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: _showSidebar ? StudioTheme.accentCyanSurface : StudioTheme.obsidianElevated,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(
                  Icons.tune_rounded,
                  size: 16,
                  color: _showSidebar ? StudioTheme.accentCyanBright : StudioTheme.textSecondary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _animatedChromePod({
    required bool visible,
    required Offset hiddenOffset,
    required Widget child,
  }) {
    return IgnorePointer(
      ignoring: !visible,
      child: AnimatedSlide(
        offset: visible ? Offset.zero : hiddenOffset,
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOutCubic,
        child: AnimatedOpacity(
          opacity: visible ? 1.0 : 0.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          child: child,
        ),
      ),
    );
  }

  Widget _buildFocusModeExitPill() {
    return GlassPod(
      height: 38,
      borderRadius: StudioRadius.pill,
      enableBlur: !_controller.isPlaying,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: Icon(
              _controller.isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
              size: 18,
              color: StudioTheme.accentCyanBright,
            ),
            tooltip: _controller.isPlaying ? 'Pause' : 'Play Animation',
            padding: EdgeInsets.zero,
            visualDensity: VisualDensity.compact,
            constraints: const BoxConstraints(minWidth: 30, minHeight: 30),
            onPressed: () {
              StudioHaptics.selection();
              _controller.togglePlay();
            },
          ),
          Container(
            width: 1,
            height: 16,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: StudioTheme.glassRimSubtle,
          ),
          InkWell(
            onTap: _toggleFocusMode,
            borderRadius: BorderRadius.circular(StudioRadius.pill),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.fullscreen_exit_rounded,
                    size: 15,
                    color: StudioTheme.textPrimary,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Exit Focus',
                    style: StudioText.caption.copyWith(
                      color: StudioTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizontalToolRibbon() {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final highLoadPlaying =
            _controller.isPlaying && _controller.document.animations.length > 80;
        return GlassPod(
          height: 46,
          borderRadius: 14,
          enableBlur: !highLoadPlaying,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            child: Row(
              children: [
                _horizontalToolTile(Icons.near_me_outlined, 'Select', EditorTool.select),
                _horizontalToolTile(Icons.timeline, 'Nodes', EditorTool.nodeEdit),
                _horizontalToolTile(Icons.edit_outlined, 'Pen', EditorTool.pen),
                _horizontalToolTile(Icons.auto_fix_normal_outlined, 'Eraser', EditorTool.eraser),
                _horizontalToolTile(Icons.crop_square_rounded, 'Rect', EditorTool.rectangle),
                _horizontalToolTile(Icons.circle_outlined, 'Ellipse', EditorTool.ellipse),
                _horizontalToolTile(Icons.star_border_rounded, 'Star', EditorTool.star),
                _horizontalToolTile(Icons.title, 'Text', EditorTool.text),
                _horizontalToolTile(Icons.colorize_rounded, 'Pick', EditorTool.eyedropper),
                const VerticalDivider(color: StudioTheme.obsidianBorder, width: 16, indent: 6, endIndent: 6),
                IconButton(
                  icon: Icon(
                    _controller.penOnlyMode ? Icons.draw_outlined : Icons.touch_app_outlined,
                    color: _controller.penOnlyMode ? StudioTheme.accentCyanBright : StudioTheme.textSecondary,
                    size: 17,
                  ),
                  tooltip: 'Stylus-Only vs Touch Inking',
                  onPressed: () {
                    setState(() {
                      _controller.penOnlyMode = !_controller.penOnlyMode;
                    });
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _horizontalToolTile(IconData icon, String label, EditorTool tool) {
    final isSelected = _controller.currentTool == tool;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: InkWell(
        onTap: () => _controller.currentTool = tool,
        borderRadius: BorderRadius.circular(9),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? StudioTheme.accentCyan : Colors.transparent,
            borderRadius: BorderRadius.circular(9),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 15,
                color: isSelected ? StudioTheme.textPrimary : StudioTheme.textSecondary,
              ),
              const SizedBox(width: 5),
              Text(
                label,
                style: TextStyle(
                  color: isSelected ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildToolPalette() {
    return ListenableBuilder(
      listenable: _controller,
      builder: (context, _) {
        final highLoadPlaying =
            _controller.isPlaying && _controller.document.animations.length > 80;
        return GlassPod(
          width: StudioSize.toolDockWidth,
          borderRadius: StudioRadius.island,
          enableBlur: !highLoadPlaying,
          child: Column(
            children: [
              // Scrollable upper tool section inside the floating capsule
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _toolButton(
                        icon: StudioIconType.select,
                        tool: EditorTool.select,
                        tooltip: 'Select & Transform (V)',
                      ),
                      _toolButton(
                        icon: StudioIconType.nodeEdit,
                        tool: EditorTool.nodeEdit,
                        tooltip: 'Direct Node Edit (A)',
                      ),
                      _toolButton(
                        icon: StudioIconType.pen,
                        tool: EditorTool.pen,
                        tooltip: 'Stylus Vector Pen (P)',
                      ),
                      _toolButton(
                        icon: StudioIconType.eraser,
                        tool: EditorTool.eraser,
                        tooltip: 'Vector Eraser (E)',
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        child: Container(height: 1, color: StudioTheme.glassRimSubtle),
                      ),
                      _toolButton(
                        icon: StudioIconType.rectangle,
                        tool: EditorTool.rectangle,
                        tooltip: 'Rectangle (R)',
                      ),
                      _toolButton(
                        icon: StudioIconType.ellipse,
                        tool: EditorTool.ellipse,
                        tooltip: 'Ellipse (O)',
                      ),
                      _toolButton(
                        icon: StudioIconType.star,
                        tool: EditorTool.star,
                        tooltip: 'Star / Badge Polygon',
                      ),
                      _toolButton(
                        icon: StudioIconType.text,
                        tool: EditorTool.text,
                        tooltip: 'Text (T)',
                      ),
                      // Eyedropper Color Sampler (I)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Tooltip(
                          message: 'Eyedropper Color Sampler (I)',
                          child: InkWell(
                            onTap: () {
                              StudioHaptics.selection();
                              _controller.currentTool = EditorTool.eyedropper;
                            },
                            borderRadius: BorderRadius.circular(StudioRadius.control),
                            child: Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: _controller.currentTool == EditorTool.eyedropper
                                    ? StudioTheme.accentCyan
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(StudioRadius.control),
                              ),
                              child: Icon(
                                Icons.colorize_rounded,
                                size: 19,
                                color: _controller.currentTool == EditorTool.eyedropper
                                    ? StudioTheme.textPrimary
                                    : StudioTheme.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(height: 1, color: StudioTheme.glassRimSubtle),
              ),
              const SizedBox(height: 6),
              // Pen-only vs Touch Inking Pill Toggle
              Tooltip(
                message: _controller.penOnlyMode
                    ? 'Stylus Mode: Fingers Pan/Zoom, Stylus Draws'
                    : 'Touch Mode: Fingers Also Draw',
                child: InkWell(
                  onTap: () {
                    setState(() {
                      _controller.penOnlyMode = !_controller.penOnlyMode;
                    });
                  },
                  borderRadius: BorderRadius.circular(StudioRadius.control),
                  child: Container(
                    width: 42,
                    height: 32,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: _controller.penOnlyMode
                          ? StudioTheme.accentCyanSurface
                          : StudioTheme.glassElevatedFill,
                      borderRadius: BorderRadius.circular(StudioRadius.control),
                    ),
                    child: StudioIcon(
                      _controller.penOnlyMode ? StudioIconType.stylus : StudioIconType.touch,
                      color: _controller.penOnlyMode
                          ? StudioTheme.accentCyanBright
                          : StudioTheme.textSecondary,
                      size: 16,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              // Active Color Orb + Vertical Brush Size Scrubber Capsule
              GestureDetector(
                onVerticalDragUpdate: (details) {
                  setState(() {
                    _controller.brushSize =
                        (_controller.brushSize - details.delta.dy * 0.25).clamp(1.0, 64.0);
                  });
                },
                onTap: () async {
                  final picked = await ColorPickerDialog.show(
                    context,
                    initialColor: _controller.primaryColor,
                    documentColors: _controller.documentColors,
                  );
                  if (picked != null) {
                    setState(() {
                      _controller.primaryColor = picked;
                    });
                  }
                },
                child: Tooltip(
                  message:
                      'Active Color & Brush (${_controller.brushSize.toInt()}px — Drag vertically to resize)',
                  child: Container(
                    width: 44,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: StudioTheme.glassElevatedFill,
                      borderRadius: BorderRadius.circular(StudioRadius.card),
                      border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: Color(_controller.primaryColor.value),
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: Color(_controller.primaryColor.value).withValues(alpha: 0.4),
                                blurRadius: 8,
                              ),
                            ],
                            border: Border.all(color: StudioTheme.textPrimary, width: 1.5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${_controller.brushSize.toInt()}px',
                          style: StudioText.monoSmall.copyWith(fontSize: 9.5),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _workspaceModeSegment({
    required String label,
    required IconData icon,
    required bool isActive,
    required VoidCallback onTap,
    bool showRecDot = false,
  }) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: isActive ? StudioTheme.obsidianCard : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13.5,
              color: isActive ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
            ),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                color: isActive ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                fontSize: 12,
                fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            if (showRecDot) ...[
              const SizedBox(width: 6),
              Container(
                width: 6,
                height: 6,
                decoration: const BoxDecoration(
                  color: StudioTheme.accentAmberBright,
                  shape: BoxShape.circle,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _toolButton({
    required StudioIconType icon,
    required EditorTool tool,
    required String tooltip,
  }) {
    final isSelected = _controller.currentTool == tool;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5),
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: () => _controller.currentTool = tool,
          borderRadius: BorderRadius.circular(StudioRadius.control),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 44,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: isSelected ? StudioTheme.accentCyan : Colors.transparent,
              borderRadius: BorderRadius.circular(StudioRadius.control),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: StudioTheme.accentCyan.withValues(alpha: 0.35),
                        blurRadius: 10,
                        offset: const Offset(0, 3),
                      ),
                    ]
                  : null,
            ),
            child: StudioIcon(
              icon,
              size: 18,
              color: isSelected ? StudioTheme.textPrimary : StudioTheme.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

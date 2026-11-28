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
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Auto-restored draft: ${latest.name}'),
              duration: const Duration(seconds: 3),
              action: SnackBarAction(
                label: 'Dismiss',
                onPressed: () {},
              ),
            ),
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
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Loaded document successfully')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to load file: $e')),
        );
      }
    }
  }

  Future<void> _saveProject() async {
    try {
      final path = await FileStorageService.saveProjectFile(_controller.document);
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Saved project to $path')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save project: $e')),
        );
      }
    }
  }

  Future<void> _exportSvg() async {
    try {
      final path = await FileStorageService.exportSvgFile(_controller.renderedDocument);
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported SVG to $path')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export SVG: $e')),
        );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported PNG to $path')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export PNG: $e')),
        );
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to share: $e')),
        );
      }
    }
  }

  Future<void> _exportLottie() async {
    try {
      final path = await FileStorageService.exportLottieFile(_controller.document);
      if (path != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Exported Lottie to $path')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to export Lottie: $e')),
        );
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
                          final portraitOverlayPad = EdgeInsets.fromLTRB(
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
                                child: _buildFloatingTopHeaderBar(),
                              ),

                              // 3. Floating Horizontal Tool Ribbon Pod
                              Positioned(
                                top: 62,
                                left: 10,
                                right: 10,
                                child: _buildHorizontalToolRibbon(),
                              ),

                              // 4. Floating Inspector Drawer Sheet (above Timeline when open)
                              if (_showSidebar)
                                Positioned(
                                  left: 10,
                                  right: 10,
                                  bottom: timelineBottomSpace,
                                  height: 240,
                                  child: RightSidebar(
                                    controller: _controller,
                                    width: double.infinity,
                                    onClose: () => setState(() => _showSidebar = false),
                                  ),
                                ),

                              // 5. Floating Bottom Timeline Dope-Sheet Island
                              Positioned(
                                left: 10,
                                right: 10,
                                bottom: 8,
                                child: TimelineView(controller: _controller),
                              ),
                            ],
                          );
                        }

                        // Tablet Landscape Full-Bleed Canvas + Floating Island Pods (`>= 860dp`, e.g. TB336FU 2560x1600)
                        final landscapeOverlayPad = EdgeInsets.fromLTRB(
                          80,
                          68,
                          _showSidebar ? 314 : 16,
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
                              top: 10,
                              left: 12,
                              right: 12,
                              child: _buildFloatingTopHeaderBar(),
                            ),

                            // 4. Floating Left Stylus Tool Capsule Pod
                            Positioned(
                              top: 66,
                              left: 12,
                              bottom: timelineBottomSpace,
                              child: _buildToolPalette(),
                            ),

                            // 5. Floating Right Inspector Card Pod
                            if (_showSidebar)
                              Positioned(
                                top: 66,
                                right: 12,
                                bottom: timelineBottomSpace,
                                child: RightSidebar(
                                  controller: _controller,
                                  width: 290,
                                  onClose: () => setState(() => _showSidebar = false),
                                ),
                              ),

                            // 6. Floating Bottom Timeline Dope-Sheet Pod
                            Positioned(
                              left: 12,
                              right: 12,
                              bottom: 10,
                              child: TimelineView(controller: _controller),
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
      height: 48,
      borderRadius: 14,
      enableBlur: !highLoadPlaying,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          // Left: Back & Document Identity Pill
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 15, color: StudioTheme.textSecondary),
            tooltip: 'Back to Projects',
            visualDensity: VisualDensity.compact,
            onPressed: _handleBack,
          ),
          Flexible(
            child: InkWell(
              onTap: _promptRenameDocument,
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: StudioTheme.glassElevatedFill,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.gesture, size: 14, color: StudioTheme.accentCyanBright),
                    const SizedBox(width: 7),
                    Flexible(
                      child: Text(
                        _controller.documentName,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: StudioTheme.textPrimary,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: StudioTheme.obsidianVoid,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        '${_controller.document.width.toInt()}×${_controller.document.height.toInt()}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: StudioTheme.textMuted,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.w600,
                        ),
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
                        Text('Open Export Studio (Live Preview)...', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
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
                        Text('Quick Export Lottie (.json)', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'svg_file',
                    child: Row(
                      children: [
                        Icon(Icons.code, size: 16, color: StudioTheme.accentCyanBright),
                        SizedBox(width: 10),
                        Text('Quick Export Vector SVG (.svg)', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'png_file',
                    child: Row(
                      children: [
                        Icon(Icons.image_outlined, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Text('Quick Export PNG (1x / 2x / 4x)...', style: TextStyle(fontSize: 12.5)),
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
                        Text('Share Drawing...', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'save_project',
                    child: Row(
                      children: [
                        Icon(Icons.save_outlined, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Text('Save Project (.svgb)', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'open_file',
                    child: Row(
                      children: [
                        Icon(Icons.folder_open, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Text('Open File...', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'svg_code',
                    child: Row(
                      children: [
                        Icon(Icons.data_object, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Text('Inspect SVG Code', style: TextStyle(fontSize: 12.5)),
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
                        Text('Toggle 120Hz FPS Telemetry HUD', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'stress_benchmark',
                    child: Row(
                      children: [
                        Icon(Icons.memory, size: 16, color: StudioTheme.accentAmberBright),
                        SizedBox(width: 10),
                        Text('Run 250-Node 120Hz Stress Benchmark', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'complex_rig_benchmark',
                    child: Row(
                      children: [
                        Icon(Icons.hub_outlined, size: 16, color: StudioTheme.accentCyanBright),
                        SizedBox(width: 10),
                        Text('Run Complex Vector Rig Benchmark', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'gestures_guide',
                    child: Row(
                      children: [
                        Icon(Icons.help_outline, size: 16, color: StudioTheme.textSecondary),
                        SizedBox(width: 10),
                        Text('Studio Shortcuts & Gestures', style: TextStyle(fontSize: 12.5)),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(width: 8),

          // Inspector Toggle Pill Button
          InkWell(
            onTap: () => setState(() => _showSidebar = !_showSidebar),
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
          width: 56,
          borderRadius: 16,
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
                        icon: Icons.near_me_outlined,
                        tool: EditorTool.select,
                        tooltip: 'Select & Transform (V)',
                      ),
                      _toolButton(
                        icon: Icons.timeline,
                        tool: EditorTool.nodeEdit,
                        tooltip: 'Direct Node Edit (A)',
                      ),
                      _toolButton(
                        icon: Icons.edit_outlined,
                        tool: EditorTool.pen,
                        tooltip: 'Stylus Vector Pen (P)',
                      ),
                      _toolButton(
                        icon: Icons.auto_fix_normal_outlined,
                        tool: EditorTool.eraser,
                        tooltip: 'Vector Eraser (E)',
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
                        child: Container(height: 1, color: StudioTheme.obsidianElevated),
                      ),
                      _toolButton(
                        icon: Icons.crop_square_rounded,
                        tool: EditorTool.rectangle,
                        tooltip: 'Rectangle (R)',
                      ),
                      _toolButton(
                        icon: Icons.circle_outlined,
                        tool: EditorTool.ellipse,
                        tooltip: 'Ellipse (O)',
                      ),
                      _toolButton(
                        icon: Icons.star_border_rounded,
                        tool: EditorTool.star,
                        tooltip: 'Star / Badge Polygon',
                      ),
                      _toolButton(
                        icon: Icons.title,
                        tool: EditorTool.text,
                        tooltip: 'Text (T)',
                      ),
                    ],
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Container(height: 1, color: StudioTheme.obsidianElevated),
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
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    width: 38,
                    height: 30,
                    decoration: BoxDecoration(
                      color: _controller.penOnlyMode
                          ? StudioTheme.accentCyanSurface
                          : StudioTheme.obsidianElevated,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      _controller.penOnlyMode ? Icons.draw_outlined : Icons.touch_app_outlined,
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
                    width: 42,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    decoration: BoxDecoration(
                      color: StudioTheme.obsidianElevated,
                      borderRadius: BorderRadius.circular(12),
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
                          style: const TextStyle(
                            color: StudioTheme.textSecondary,
                            fontSize: 9.5,
                            fontWeight: FontWeight.w600,
                            fontFamily: 'monospace',
                          ),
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
    required IconData icon,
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
          borderRadius: BorderRadius.circular(11),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            width: 40,
            height: 36,
            decoration: BoxDecoration(
              color: isSelected ? StudioTheme.accentCyan : Colors.transparent,
              borderRadius: BorderRadius.circular(11),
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
            child: Icon(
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

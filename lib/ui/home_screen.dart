import 'package:flutter/material.dart';
import '../core/core.dart';
import '../render/canvas_rulers_painter.dart';
import '../render/document_painter.dart';
import '../services/compute_isolate_service.dart';
import '../services/database/database.dart';
import '../services/file_storage_service.dart';
import '../services/studio_tour_service.dart';
import 'editor_screen.dart';
import 'onboarding_guide_dialog.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_feedback.dart';
import 'widgets/studio_icons.dart';
import 'widgets/studio_loaders.dart';

enum _ProjectSortMode { recent, name, oldest }

enum _DashboardFilter { all, animated, staticOnly, templates }

/// Studio preset artboard template for "+ New File".
class ArtboardPreset {
  const ArtboardPreset({
    required this.title,
    required this.subtitle,
    required this.width,
    required this.height,
    required this.icon,
  });

  final String title;
  final String subtitle;
  final double width;
  final double height;
  final IconData icon;
}

/// Editorial Project Browser & Template Workspace (Figma / Rive / Linear dark studio aesthetic).
///
/// Decodes project summaries in a background Isolate (`ComputeIsolateService`)
/// and renders live miniature vector artboard thumbnails on both the template shelf
/// and the project cards.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    this.database,
    this.ownsDatabase = false,
    this.preloadedProjects,
    this.preloadedSummaries,
  });

  final AppDatabase? database;
  final bool ownsDatabase;
  final List<Project>? preloadedProjects;
  final Map<String, DocumentMetadataSummary>? preloadedSummaries;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppDatabase _database;
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';
  _ProjectSortMode _sortMode = _ProjectSortMode.recent;
  _DashboardFilter _activeFilter = _DashboardFilter.all;
  bool _isListView = false;
  bool _isSelectionMode = false;
  final Set<String> _selectedProjectIds = {};
  bool _isLoading = true;
  List<Project> _projects = [];
  Map<String, DocumentMetadataSummary> _summaries = {};

  late final Document _guidedLabPreviewDoc;
  late final Map<String, Document> _templatePreviewDocs;

  static const List<ArtboardPreset> _presets = [
    ArtboardPreset(
      title: 'Tablet Landscape (4:3)',
      subtitle: '1024 × 768 px',
      width: 1024,
      height: 768,
      icon: Icons.tablet_android,
    ),
    ArtboardPreset(
      title: 'Full HD Motion (16:9)',
      subtitle: '1920 × 1080 px',
      width: 1920,
      height: 1080,
      icon: Icons.movie_creation_outlined,
    ),
    ArtboardPreset(
      title: 'Square Icon / Emblem (1:1)',
      subtitle: '1080 × 1080 px',
      width: 1080,
      height: 1080,
      icon: Icons.crop_square,
    ),
    ArtboardPreset(
      title: 'Vertical Story (9:16)',
      subtitle: '1080 × 1920 px',
      width: 1080,
      height: 1920,
      icon: Icons.stay_current_portrait,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _database = widget.database ?? AppDatabase();
    StudioTourService.instance.init();
    _guidedLabPreviewDoc = SampleProjectsCatalog.buildGuidedTutorialStarterDocument();
    _templatePreviewDocs = {
      for (final t in SampleProjectsCatalog.templates) t.id: t.builder(),
    };
    if (widget.preloadedProjects != null) {
      _projects = List<Project>.from(widget.preloadedProjects!);
      _summaries = Map<String, DocumentMetadataSummary>.from(
        widget.preloadedSummaries ?? const {},
      );
      _isLoading = false;
    } else {
      _loadProjects();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    if (widget.database == null || widget.ownsDatabase) {
      _database.close();
    }
    super.dispose();
  }

  Future<void> _loadProjects() async {
    setState(() => _isLoading = true);
    try {
      final list = await _database.getAllProjects();
      final rawMap = <String, String>{
        for (final p in list) p.id: p.jsonContent,
      };
      final summaries = await ComputeIsolateService.decodeProjectSummariesAsync(rawMap);
      if (mounted) {
        setState(() {
          _projects = list;
          _summaries = summaries;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _createNewProject({
    double width = 1024,
    double height = 768,
    String title = 'Untitled Drawing',
    RgbaColor background = const RgbaColor(0xFF121317),
  }) async {
    final newId = 'proj_${DateTime.now().millisecondsSinceEpoch}';
    final defaultDoc = Document(
      width: width,
      height: height,
      background: background,
    ).insertNode(
      const GroupNode(id: 'layer_1', name: 'Layer 1'),
    );
    final json = await ComputeIsolateService.encodeProjectAsync(defaultDoc);

    await _database.saveDraft(
      projectId: newId,
      name: title,
      jsonContent: json,
    );

    final project = await _database.getProjectById(newId);
    if (project != null && mounted) {
      await Navigator.push<void>(
        context,
        MaterialPageRoute(
          builder: (_) => EditorScreen(
            database: _database,
            initialProject: project,
            initialDocument: defaultDoc,
          ),
        ),
      );
      _loadProjects();
    }
  }

  Future<void> _showPresetPicker() async {
    var darkCanvas = true;
    final selected = await showDialog<ArtboardPreset>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) {
          return Dialog(
            backgroundColor: Colors.transparent,
            elevation: 0,
            child: GlassPod(
              width: 460,
              borderRadius: StudioRadius.island,
              padding: const EdgeInsets.all(StudioSpace.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      const StudioIcon(
                        StudioIconType.brandMark,
                        size: 18,
                        color: StudioTheme.accentCyanBright,
                      ),
                      const SizedBox(width: 10),
                      const Text('New Artboard Studio', style: StudioText.screenTitle),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close_rounded, size: 18, color: StudioTheme.textMuted),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Canvas Background Choice (Carbon Graphite vs Light Paper)
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: StudioTheme.glassRecessedFill,
                      borderRadius: BorderRadius.circular(StudioRadius.control),
                      border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              StudioHaptics.selection();
                              setModalState(() => darkCanvas = true);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: darkCanvas ? StudioTheme.accentCyanSurface : Colors.transparent,
                                borderRadius: BorderRadius.circular(StudioRadius.chip),
                              ),
                              child: Text(
                                'Carbon Graphite (#121317)',
                                style: StudioText.caption.copyWith(
                                  color: darkCanvas ? StudioTheme.accentCyanBright : StudioTheme.textSecondary,
                                  fontWeight: darkCanvas ? FontWeight.w600 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () {
                              StudioHaptics.selection();
                              setModalState(() => darkCanvas = false);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: !darkCanvas ? StudioTheme.accentCyanSurface : Colors.transparent,
                                borderRadius: BorderRadius.circular(StudioRadius.chip),
                              ),
                              child: Text(
                                'Light Paper (#F8FAFC)',
                                style: StudioText.caption.copyWith(
                                  color: !darkCanvas ? StudioTheme.accentCyanBright : StudioTheme.textSecondary,
                                  fontWeight: !darkCanvas ? FontWeight.w600 : FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  for (final preset in _presets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () {
                          StudioHaptics.selection();
                          Navigator.pop(context, preset);
                        },
                        borderRadius: BorderRadius.circular(StudioRadius.card),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: StudioTheme.glassElevatedFill,
                            borderRadius: BorderRadius.circular(StudioRadius.card),
                            border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                          ),
                          child: Row(
                            children: [
                              // Proportional Aspect-Ratio Wireframe Thumbnail
                              Container(
                                width: 42,
                                height: 34,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: StudioTheme.obsidianVoid,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                                ),
                                child: AspectRatio(
                                  aspectRatio: (preset.width / preset.height).clamp(0.45, 2.0),
                                  child: Container(
                                    margin: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: darkCanvas
                                          ? const Color(0xFF191B20)
                                          : const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(2.5),
                                      border: Border.all(
                                        color: StudioTheme.accentCyanBright.withValues(alpha: 0.7),
                                        width: 1.0,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      preset.title,
                                      style: StudioText.label.copyWith(fontSize: 12.5),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      preset.subtitle,
                                      style: StudioText.monoSmall.copyWith(
                                        color: StudioTheme.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right_rounded, color: StudioTheme.textMuted, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );

    if (selected != null) {
      await _createNewProject(
        width: selected.width,
        height: selected.height,
        background: darkCanvas ? const RgbaColor(0xFF121317) : const RgbaColor(0xFFF8FAFC),
      );
    }
  }

  Future<void> _importFile() async {
    try {
      final doc = await FileStorageService.openProjectOrSvg();
      if (doc != null && mounted) {
        final newId = 'proj_${DateTime.now().millisecondsSinceEpoch}';
        final json = await ComputeIsolateService.encodeProjectAsync(doc);
        await _database.saveDraft(
          projectId: newId,
          name: 'Imported Drawing',
          jsonContent: json,
        );
        final project = await _database.getProjectById(newId);
        if (project != null && mounted) {
          await Navigator.push<void>(
            context,
            MaterialPageRoute(
              builder: (_) => EditorScreen(
                database: _database,
                initialProject: project,
                initialDocument: doc,
              ),
            ),
          );
          _loadProjects();
        }
      }
    } catch (e) {
      if (mounted) {
        StudioToast.show(context, 'Failed to import: $e', tone: StudioToastTone.error);
      }
    }
  }

  Future<void> _openProject(
    Project project, {
    Document? preDecodedDocument,
    bool startWithGuidedTutorial = false,
  }) async {
    final doc = preDecodedDocument ??
        _summaries[project.id]?.document ??
        await ComputeIsolateService.decodeProjectAsync(project.jsonContent);
    if (!mounted) return;
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => EditorScreen(
          database: _database,
          initialProject: project,
          initialDocument: doc,
          startWithGuidedTutorial: startWithGuidedTutorial,
        ),
      ),
    );
    _loadProjects();
  }

  Future<void> _startGuidedAnimationLab() async {
    await StudioTourService.instance.resetTourForReplay();
    final newId = 'proj_tutorial_${DateTime.now().millisecondsSinceEpoch}';
    final tutorialDoc = SampleProjectsCatalog.buildGuidedTutorialStarterDocument();
    final json = await ComputeIsolateService.encodeProjectAsync(tutorialDoc);

    await _database.saveDraft(
      projectId: newId,
      name: 'Guided Animation Lab',
      jsonContent: json,
    );

    final project = await _database.getProjectById(newId);
    if (project != null && mounted) {
      await _openProject(
        project,
        preDecodedDocument: tutorialDoc,
        startWithGuidedTutorial: true,
      );
    }
  }

  Future<void> _launchSampleTemplate(SampleProjectTemplate template) async {
    final newId = 'proj_${template.id}_${DateTime.now().millisecondsSinceEpoch}';
    final doc = template.builder();
    final json = await ComputeIsolateService.encodeProjectAsync(doc);

    await _database.saveDraft(
      projectId: newId,
      name: template.title,
      jsonContent: json,
    );

    final project = await _database.getProjectById(newId);
    if (project != null && mounted) {
      await _openProject(project, preDecodedDocument: doc);
    }
  }

  Future<void> _duplicateProject(Project project) async {
    final newId = 'proj_${DateTime.now().millisecondsSinceEpoch}';
    await _database.duplicateProject(project.id, newId, '${project.name} Copy');
    _loadProjects();
  }

  Future<void> _renameProject(Project project) async {
    final ctrl = TextEditingController(text: project.name);
    final newName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: StudioTheme.obsidianElevated,
        title: const Text('Rename Project', style: TextStyle(color: StudioTheme.textPrimary, fontSize: 15)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          style: const TextStyle(color: StudioTheme.textPrimary),
          decoration: const InputDecoration(
            hintText: 'Project Name',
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
      await _database.renameProject(project.id, newName);
      _loadProjects();
    }
  }

  Future<void> _deleteProject(Project project) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: StudioTheme.obsidianElevated,
        title: const Text('Delete Project?', style: TextStyle(color: StudioTheme.textPrimary, fontSize: 15)),
        content: Text(
          'Are you sure you want to delete "${project.name}"? This cannot be undone.',
          style: const TextStyle(color: StudioTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: StudioTheme.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: StudioTheme.dangerCrimson),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await _database.deleteProject(project.id);
      _loadProjects();
    }
  }

  bool _isProjectAnimated(Project p) {
    final doc = _summaries[p.id]?.document;
    return doc != null && doc.animations.isNotEmpty;
  }

  void _enterSelectionMode(String initialProjectId) {
    StudioHaptics.impact();
    setState(() {
      _isSelectionMode = true;
      _selectedProjectIds.add(initialProjectId);
    });
  }

  void _toggleProjectSelected(String projectId) {
    StudioHaptics.selection();
    setState(() {
      if (_selectedProjectIds.contains(projectId)) {
        _selectedProjectIds.remove(projectId);
        if (_selectedProjectIds.isEmpty) {
          _isSelectionMode = false;
        }
      } else {
        _selectedProjectIds.add(projectId);
      }
    });
  }

  void _exitSelectionMode() {
    StudioHaptics.selection();
    setState(() {
      _isSelectionMode = false;
      _selectedProjectIds.clear();
    });
  }

  Future<void> _batchDuplicateSelected() async {
    final selected = _projects.where((p) => _selectedProjectIds.contains(p.id)).toList();
    if (selected.isEmpty) return;
    StudioHaptics.impact();
    var ts = DateTime.now().millisecondsSinceEpoch;
    for (final p in selected) {
      ts++;
      await _database.duplicateProject(p.id, 'proj_$ts', '${p.name} Copy');
    }
    if (mounted) {
      StudioToast.show(
        context,
        'Duplicated ${selected.length} ${selected.length == 1 ? 'project' : 'projects'}',
        tone: StudioToastTone.success,
        icon: Icons.copy_rounded,
      );
    }
    _exitSelectionMode();
    await _loadProjects();
  }

  Future<void> _batchDeleteSelected() async {
    final count = _selectedProjectIds.length;
    if (count == 0) return;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: StudioTheme.obsidianElevated,
        title: Text(
          'Delete $count ${count == 1 ? 'Project' : 'Projects'}?',
          style: const TextStyle(color: StudioTheme.textPrimary, fontSize: 15),
        ),
        content: Text(
          'Are you sure you want to permanently delete $count selected ${count == 1 ? 'project' : 'projects'}? This cannot be undone.',
          style: const TextStyle(color: StudioTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel', style: TextStyle(color: StudioTheme.textSecondary)),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: StudioTheme.dangerCrimson),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete All', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    StudioHaptics.destructive();
    for (final id in _selectedProjectIds.toList()) {
      await _database.deleteProject(id);
    }
    if (mounted) {
      StudioToast.show(
        context,
        'Deleted $count ${count == 1 ? 'project' : 'projects'}',
        tone: StudioToastTone.warning,
        icon: Icons.delete_outline_rounded,
      );
    }
    _exitSelectionMode();
    await _loadProjects();
  }

  @override
  Widget build(BuildContext context) {
    final animatedCount = _projects.where(_isProjectAnimated).length;
    final staticCount = _projects.length - animatedCount;

    final filtered = _projects.where((p) {
      if (_searchQuery.isNotEmpty &&
          !p.name.toLowerCase().contains(_searchQuery.toLowerCase())) {
        return false;
      }
      return switch (_activeFilter) {
        _DashboardFilter.animated => _isProjectAnimated(p),
        _DashboardFilter.staticOnly => !_isProjectAnimated(p),
        _DashboardFilter.all || _DashboardFilter.templates => true,
      };
    }).toList();

    switch (_sortMode) {
      case _ProjectSortMode.recent:
        filtered.sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
      case _ProjectSortMode.name:
        filtered.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      case _ProjectSortMode.oldest:
        filtered.sort((a, b) => a.updatedAt.compareTo(b.updatedAt));
    }

    return Scaffold(
      backgroundColor: StudioTheme.obsidianVoid,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Subtle Infinite Dot-Matrix Studio Backdrop
          const RepaintBoundary(
            child: CustomPaint(
              painter: InfiniteDotVoidPainter(
                viewportOffset: Offset.zero,
                viewportScale: 1.0,
              ),
            ),
          ),

          // 2. Soft Top Ambient Studio Glow
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, -0.95),
                radius: 1.1,
                colors: [
                  Color(0x1C6366F1),
                  Color(0x08F43F5E),
                  Color(0x000B0C0E),
                ],
                stops: [0.0, 0.4, 1.0],
              ),
            ),
          ),

          // 3. Responsive Tablet Studio Dashboard Layout (Left Rail on >= 960dp)
          SafeArea(
            child: LayoutBuilder(
              builder: (context, rootConstraints) {
                final showLeftRail = rootConstraints.maxWidth >= 960;

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (showLeftRail)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 12, 0, 12),
                              child: _buildWorkspaceSidebar(
                                totalCount: _projects.length,
                                animatedCount: animatedCount,
                                staticCount: staticCount,
                              ),
                            ),
                          Expanded(
                            child: Stack(
                              children: [
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Floating Smoked-Glass Top Dashboard Island Bar
                                    Padding(
                                      padding: EdgeInsets.fromLTRB(
                                        showLeftRail ? 14 : 16,
                                        12,
                                        16,
                                        showLeftRail ? 10 : 8,
                                      ),
                                      child: _buildFloatingDashboardHeader(
                                        showBrand: !showLeftRail,
                                      ),
                                    ),

                                    // Compact Filter Chips Row on narrow/portrait (< 960dp)
                                    if (!showLeftRail)
                                      Padding(
                                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                                        child: SingleChildScrollView(
                                          scrollDirection: Axis.horizontal,
                                          child: Row(
                                            children: [
                                              _compactFilterChip('All Files', _projects.length, _DashboardFilter.all),
                                              const SizedBox(width: 8),
                                              _compactFilterChip('Animated', animatedCount, _DashboardFilter.animated),
                                              const SizedBox(width: 8),
                                              _compactFilterChip('Static', staticCount, _DashboardFilter.staticOnly),
                                              const SizedBox(width: 8),
                                              _compactFilterChip(
                                                'Templates',
                                                SampleProjectsCatalog.templates.length + 1,
                                                _DashboardFilter.templates,
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),

                                    if (_isLoading)
                                      const Expanded(
                                        child: StudioProjectGridSkeleton(),
                                      )
                                    else if (_activeFilter == _DashboardFilter.templates)
                                      Expanded(
                                        child: _buildFullTemplatesBrowser(),
                                      )
                                    else
                                      Expanded(
                                        child: LayoutBuilder(
                                          builder: (context, constraints) {
                                            final isWide = constraints.maxWidth >= 740;
                                            final gridCols = constraints.maxWidth >= 1220
                                                ? 4
                                                : (constraints.maxWidth >= 720 ? 3 : 2);
                                            final showNewCard = _searchQuery.isEmpty &&
                                                filtered.isNotEmpty &&
                                                !_isSelectionMode;
                                            final sectionTitle = switch (_activeFilter) {
                                              _DashboardFilter.animated => 'Animated Projects',
                                              _DashboardFilter.staticOnly => 'Static Vector Files',
                                              _ => 'Recent Files',
                                            };

                                            return CustomScrollView(
                                              physics: const BouncingScrollPhysics(
                                                parent: AlwaysScrollableScrollPhysics(),
                                              ),
                                              slivers: [
                                                // 1. Editorial Hero Row (only on All Files when not searching)
                                                if (_activeFilter == _DashboardFilter.all &&
                                                    _searchQuery.isEmpty)
                                                  SliverToBoxAdapter(
                                                    child: Padding(
                                                      padding: const EdgeInsets.fromLTRB(14, 2, 16, 16),
                                                      child: _buildHeroWorkspaceRow(filtered, isWide: isWide),
                                                    ),
                                                  ),

                                                // 2. Recent Files Section Header + Select, Sort & View Mode Controls
                                                SliverToBoxAdapter(
                                                  child: Padding(
                                                    padding: const EdgeInsets.fromLTRB(18, 4, 18, 10),
                                                    child: Row(
                                                      children: [
                                                        Text(sectionTitle, style: StudioText.sectionHeader),
                                                        const SizedBox(width: 8),
                                                        Container(
                                                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                                          decoration: BoxDecoration(
                                                            color: StudioTheme.glassElevatedFill,
                                                            borderRadius: BorderRadius.circular(StudioRadius.chip),
                                                            border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                                                          ),
                                                          child: Text(
                                                            '${filtered.length}',
                                                            style: StudioText.monoSmall.copyWith(color: StudioTheme.textPrimary),
                                                          ),
                                                        ),
                                                        const Spacer(),
                                                        // Batch Select Toggle Pill
                                                        if (filtered.isNotEmpty) ...[
                                                          InkWell(
                                                            onTap: () {
                                                              if (_isSelectionMode) {
                                                                _exitSelectionMode();
                                                              } else {
                                                                StudioHaptics.selection();
                                                                setState(() => _isSelectionMode = true);
                                                              }
                                                            },
                                                            borderRadius: BorderRadius.circular(StudioRadius.control),
                                                            child: Container(
                                                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                                              decoration: BoxDecoration(
                                                                color: _isSelectionMode
                                                                    ? StudioTheme.accentCyanSurface
                                                                    : StudioTheme.glassRecessedFill,
                                                                borderRadius: BorderRadius.circular(StudioRadius.control),
                                                                border: Border.all(
                                                                  color: _isSelectionMode
                                                                      ? StudioTheme.accentCyan
                                                                      : StudioTheme.glassRimSubtle,
                                                                  width: 0.8,
                                                                ),
                                                              ),
                                                              child: Row(
                                                                mainAxisSize: MainAxisSize.min,
                                                                children: [
                                                                  Icon(
                                                                    _isSelectionMode
                                                                        ? Icons.close_rounded
                                                                        : Icons.checklist_rounded,
                                                                    size: 13,
                                                                    color: _isSelectionMode
                                                                        ? StudioTheme.accentCyanBright
                                                                        : StudioTheme.textSecondary,
                                                                  ),
                                                                  const SizedBox(width: 5),
                                                                  Text(
                                                                    _isSelectionMode ? 'Cancel' : 'Select',
                                                                    style: StudioText.caption.copyWith(
                                                                      fontSize: 11,
                                                                      color: _isSelectionMode
                                                                          ? StudioTheme.accentCyanBright
                                                                          : StudioTheme.textSecondary,
                                                                      fontWeight: FontWeight.w600,
                                                                    ),
                                                                  ),
                                                                ],
                                                              ),
                                                            ),
                                                          ),
                                                          const SizedBox(width: 8),
                                                        ],
                                                        // Sort Segmented Pill
                                                        Container(
                                                          padding: const EdgeInsets.all(2),
                                                          decoration: BoxDecoration(
                                                            color: StudioTheme.glassRecessedFill,
                                                            borderRadius: BorderRadius.circular(StudioRadius.control),
                                                            border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              _sortChip('Recent', _ProjectSortMode.recent),
                                                              _sortChip('Name', _ProjectSortMode.name),
                                                              _sortChip('Oldest', _ProjectSortMode.oldest),
                                                            ],
                                                          ),
                                                        ),
                                                        const SizedBox(width: 8),
                                                        // Grid / Compact List Toggle Pill
                                                        Container(
                                                          padding: const EdgeInsets.all(2),
                                                          decoration: BoxDecoration(
                                                            color: StudioTheme.glassRecessedFill,
                                                            borderRadius: BorderRadius.circular(StudioRadius.control),
                                                            border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                                                          ),
                                                          child: Row(
                                                            mainAxisSize: MainAxisSize.min,
                                                            children: [
                                                              _viewModeBtn(
                                                                icon: Icons.grid_view_rounded,
                                                                tooltip: 'Grid View',
                                                                active: !_isListView,
                                                                onTap: () {
                                                                  StudioHaptics.selection();
                                                                  setState(() => _isListView = false);
                                                                },
                                                              ),
                                                              _viewModeBtn(
                                                                icon: Icons.view_list_rounded,
                                                                tooltip: 'Compact List View',
                                                                active: _isListView,
                                                                onTap: () {
                                                                  StudioHaptics.selection();
                                                                  setState(() => _isListView = true);
                                                                },
                                                              ),
                                                            ],
                                                          ),
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ),

                                                // 3. Recent Files Gallery (Grid with + New Canvas card, List, or Empty State)
                                                if (filtered.isEmpty)
                                                  SliverToBoxAdapter(
                                                    child: Padding(
                                                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                                                      child: _buildEmptyState(),
                                                    ),
                                                  )
                                                else if (_isListView)
                                                  SliverPadding(
                                                    padding: const EdgeInsets.fromLTRB(14, 4, 16, 16),
                                                    sliver: SliverList.separated(
                                                      itemCount: filtered.length,
                                                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                                                      itemBuilder: (context, index) => _buildProjectListTile(filtered[index]),
                                                    ),
                                                  )
                                                else
                                                  SliverPadding(
                                                    padding: const EdgeInsets.fromLTRB(14, 4, 16, 18),
                                                    sliver: SliverGrid(
                                                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                                                        crossAxisCount: gridCols,
                                                        crossAxisSpacing: 16,
                                                        mainAxisSpacing: 16,
                                                        childAspectRatio: 1.28,
                                                      ),
                                                      delegate: SliverChildBuilderDelegate(
                                                        (context, index) {
                                                          if (showNewCard && index == filtered.length) {
                                                            return _buildNewCanvasGhostCard();
                                                          }
                                                          return _buildProjectCard(filtered[index]);
                                                        },
                                                        childCount: filtered.length + (showNewCard ? 1 : 0),
                                                      ),
                                                    ),
                                                  ),

                                                // 4. Expanded Visual Studio Templates Showcase (on All Files)
                                                if (_activeFilter == _DashboardFilter.all)
                                                  SliverToBoxAdapter(
                                                    child: Padding(
                                                      padding: EdgeInsets.only(
                                                        top: 4,
                                                        bottom: _isSelectionMode ? 84 : 24,
                                                      ),
                                                      child: _buildVisualTemplateShelf(),
                                                    ),
                                                  ),
                                              ],
                                            );
                                          },
                                        ),
                                      ),
                                  ],
                                ),

                                // Floating Smoked-Glass Batch Action Bar (D2)
                                if (_isSelectionMode)
                                  Positioned(
                                    left: 20,
                                    right: 20,
                                    bottom: 14,
                                    child: Center(
                                      child: _buildBatchActionBar(filtered),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 5. Slim Frosted Bottom Studio Status Strip
                    if (!_isLoading) _buildStudioStatusFooter(_projects.length),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFloatingDashboardHeader({required bool showBrand}) {
    return GlassPod(
      height: 56,
      borderRadius: StudioRadius.island,
      enableBlur: false,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          if (showBrand) ...[
            // Brand Identity (Hero target on compact viewports)
            Hero(
              tag: 'studio_brand_mark',
              child: Container(
                width: 34,
                height: 34,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: StudioTheme.accentCyanSurface,
                  borderRadius: BorderRadius.circular(StudioRadius.control),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: const StudioIcon(
                  StudioIconType.brandMark,
                  color: StudioTheme.accentCyanBright,
                  size: 17,
                ),
              ),
            ),
            const SizedBox(width: 10),
            const Text('SVG Builder', style: StudioText.screenTitle),
            const SizedBox(width: 16),
          ],

          // Recessed Glass Search Pill
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 360),
                child: SizedBox(
                  height: 36,
                  child: TextField(
                    controller: _searchController,
                    style: StudioText.body.copyWith(fontSize: 12.5),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: StudioTheme.glassRecessedFill,
                      hintText: 'Search files...',
                      hintStyle: StudioText.caption.copyWith(color: StudioTheme.textMuted),
                      prefixIcon: const Icon(Icons.search_rounded, size: 16, color: StudioTheme.textMuted),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded, size: 14, color: StudioTheme.textMuted),
                              tooltip: 'Clear Search',
                              padding: EdgeInsets.zero,
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(StudioRadius.control),
                        borderSide: const BorderSide(color: StudioTheme.glassRimSubtle, width: 0.8),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(StudioRadius.control),
                        borderSide: const BorderSide(color: StudioTheme.accentCyan, width: 1.2),
                      ),
                    ),
                    onChanged: (val) => setState(() => _searchQuery = val),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),

          // Utility Icon Actions
          IconButton(
            icon: const Icon(Icons.folder_open_rounded, size: 18, color: StudioTheme.textSecondary),
            tooltip: 'Import SVG or .svgb',
            visualDensity: VisualDensity.compact,
            onPressed: _importFile,
          ),
          IconButton(
            icon: const Icon(Icons.help_outline_rounded, size: 18, color: StudioTheme.textSecondary),
            tooltip: 'Tablet Gestures Guide',
            visualDensity: VisualDensity.compact,
            onPressed: () => OnboardingGuideDialog.show(context),
          ),
          const SizedBox(width: 6),

          // Dedicated "Take Guided Tour" Universal Pill
          ValueListenableBuilder<bool>(
            valueListenable: StudioTourService.instance.hasCompletedNotifier,
            builder: (context, completed, _) {
              return InkWell(
                onTap: _startGuidedAnimationLab,
                borderRadius: BorderRadius.circular(StudioRadius.control),
                child: Container(
                  height: 36,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: completed
                        ? StudioTheme.glassElevatedFill
                        : StudioTheme.accentCyanSurface,
                    borderRadius: BorderRadius.circular(StudioRadius.control),
                    border: Border.all(
                      color: completed ? StudioTheme.glassRimSubtle : StudioTheme.accentCyan,
                      width: 0.9,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      StudioIcon(
                        StudioIconType.tourCompass,
                        size: 14,
                        color: StudioTheme.accentCyanBright,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        completed ? 'Replay Tour' : 'Guided Tour',
                        style: StudioText.label,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(width: 8),

          // Presets Glass Pill
          InkWell(
            onTap: _showPresetPicker,
            borderRadius: BorderRadius.circular(StudioRadius.control),
            child: Container(
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: StudioTheme.glassElevatedFill,
                borderRadius: BorderRadius.circular(StudioRadius.control),
                border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
              ),
              child: const Text('Presets', style: StudioText.label),
            ),
          ),
          const SizedBox(width: 8),

          // Coral-Rose Primary "+ New File" CTA
          SizedBox(
            height: 36,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: StudioTheme.accentAmber,
                foregroundColor: StudioTheme.obsidianVoid,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(StudioRadius.control),
                ),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                minimumSize: Size.zero,
              ),
              icon: const Icon(Icons.add_rounded, size: 17),
              label: Text(
                'New File',
                style: StudioText.label.copyWith(
                  color: StudioTheme.obsidianVoid,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => _createNewProject(),
            ),
          ),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // EDITORIAL HERO ROW: Continue Working + Quick Start 2×2 Bento
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildHeroWorkspaceRow(List<Project> projects, {required bool isWide}) {
    final latestProject = projects.isNotEmpty ? projects.first : null;
    final heroCard = latestProject != null
        ? _buildContinueWorkingHeroCard(latestProject)
        : _buildWelcomeHeroCard();
    final quickStartBento = _buildQuickStartBento();

    if (isWide) {
      return SizedBox(
        height: 214,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(flex: 6, child: heroCard),
            const SizedBox(width: 14),
            Expanded(flex: 4, child: quickStartBento),
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(height: 196, child: heroCard),
        const SizedBox(height: 12),
        SizedBox(height: 168, child: quickStartBento),
      ],
    );
  }

  Widget _buildContinueWorkingHeroCard(Project project) {
    final summary = _summaries[project.id];
    final docW = summary?.width ?? 1024.0;
    final docH = summary?.height ?? 768.0;
    final elementCount = summary?.elementCount ?? 0;
    final previewDoc = summary?.document;
    final isAnimated = previewDoc != null && previewDoc.animations.isNotEmpty;
    final updatedStr = _formatTimestamp(project.updatedAt);

    return InkWell(
      onTap: () {
        StudioHaptics.selection();
        _openProject(project);
      },
      borderRadius: BorderRadius.circular(StudioRadius.island),
      child: GlassPod(
        borderRadius: StudioRadius.island,
        enableBlur: false,
        tintColor: StudioTheme.glassIndigoTint,
        rimColor: StudioTheme.accentCyan.withValues(alpha: 0.35),
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            // Large Live Vector Artboard Stage
            Expanded(
              flex: 5,
              child: Container(
                decoration: BoxDecoration(
                  color: StudioTheme.glassRecessedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.card),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                clipBehavior: Clip.antiAlias,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: AspectRatio(
                        aspectRatio: (docW / docH).clamp(0.6, 2.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: previewDoc?.background != null
                                ? Color(previewDoc!.background!.value)
                                : StudioTheme.obsidianSurface,
                            borderRadius: BorderRadius.circular(StudioRadius.pill),
                          ),
                          clipBehavior: Clip.hardEdge,
                          child: previewDoc != null && elementCount > 0
                              ? FittedBox(
                                  fit: BoxFit.contain,
                                  child: SizedBox(
                                    width: docW,
                                    height: docH,
                                    child: RepaintBoundary(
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
                                )
                              : _buildBlankArtboardPreview(docW, docH),
                        ),
                      ),
                    ),
                    if (isAnimated)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: _buildAnimatedPillBadge(),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 18),

            // Right: Editorial Project Info & Primary CTA
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: const BoxDecoration(
                          color: StudioTheme.accentCyanBright,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'CONTINUE WORKING',
                        style: StudioText.caption.copyWith(
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          color: StudioTheme.accentCyanBright,
                          letterSpacing: 1.1,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    project.name,
                    style: StudioText.screenTitle.copyWith(fontSize: 18),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${docW.toInt()}×${docH.toInt()} px  •  $elementCount ${elementCount == 1 ? 'layer' : 'layers'}  •  $updatedStr',
                    style: StudioText.monoSmall.copyWith(
                      color: StudioTheme.textSecondary,
                      fontSize: 11,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      SizedBox(
                        height: 36,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: StudioTheme.accentCyan,
                            foregroundColor: StudioTheme.textPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(StudioRadius.control),
                            ),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          icon: const Icon(Icons.arrow_forward_rounded, size: 15),
                          label: Text(
                            'Continue Editing',
                            style: StudioText.label.copyWith(
                              color: StudioTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onPressed: () {
                            StudioHaptics.selection();
                            _openProject(project);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        icon: const Icon(Icons.copy_rounded, size: 16, color: StudioTheme.textSecondary),
                        tooltip: 'Duplicate Project',
                        visualDensity: VisualDensity.compact,
                        style: IconButton.styleFrom(
                          backgroundColor: StudioTheme.glassElevatedFill,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(StudioRadius.control),
                            side: const BorderSide(color: StudioTheme.glassRimSubtle, width: 0.8),
                          ),
                        ),
                        onPressed: () {
                          StudioHaptics.impact();
                          _duplicateProject(project);
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildWelcomeHeroCard() {
    return InkWell(
      onTap: _startGuidedAnimationLab,
      borderRadius: BorderRadius.circular(StudioRadius.island),
      child: GlassPod(
        borderRadius: StudioRadius.island,
        enableBlur: false,
        tintColor: StudioTheme.glassCoralTint,
        rimColor: StudioTheme.accentAmber.withValues(alpha: 0.42),
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Container(
                decoration: BoxDecoration(
                  color: StudioTheme.obsidianVoid,
                  borderRadius: BorderRadius.circular(StudioRadius.card),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                clipBehavior: Clip.hardEdge,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: _guidedLabPreviewDoc.width,
                    height: _guidedLabPreviewDoc.height,
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: DocumentPainter(
                          document: _guidedLabPreviewDoc,
                          showArtboardFrame: false,
                          drawSelectionHandles: false,
                          clipToArtboard: true,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(
              flex: 5,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'INTERACTIVE STUDIO LAB',
                    style: StudioText.caption.copyWith(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: StudioTheme.accentAmberBright,
                      letterSpacing: 1.1,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Vector & Motion Studio',
                    style: StudioText.screenTitle.copyWith(fontSize: 18),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Start with the 6-step interactive animation walkthrough or pick a preset canvas on the right.',
                    style: StudioText.caption.copyWith(fontSize: 12),
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const Spacer(),
                  SizedBox(
                    height: 36,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: StudioTheme.accentAmber,
                        foregroundColor: StudioTheme.obsidianVoid,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(StudioRadius.control),
                        ),
                      ),
                      icon: const Icon(Icons.play_arrow_rounded, size: 17),
                      label: Text(
                        'Launch Guided Lab',
                        style: StudioText.label.copyWith(
                          color: StudioTheme.obsidianVoid,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: _startGuidedAnimationLab,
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

  Widget _buildQuickStartBento() {
    return GlassPod(
      borderRadius: StudioRadius.island,
      enableBlur: false,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Row(
              children: [
                Text(
                  'QUICK START',
                  style: StudioText.caption.copyWith(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.1,
                  ),
                ),
                const Spacer(),
                InkWell(
                  onTap: _showPresetPicker,
                  borderRadius: BorderRadius.circular(StudioRadius.chip),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    child: Text(
                      'All Presets →',
                      style: StudioText.caption.copyWith(
                        color: StudioTheme.accentCyanBright,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _quickStartTile(
                    title: 'Tablet 4:3',
                    subtitle: '1024 × 768',
                    ratio: 4 / 3,
                    onTap: () {
                      StudioHaptics.selection();
                      _createNewProject(width: 1024, height: 768);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _quickStartTile(
                    title: 'Motion 16:9',
                    subtitle: '1920 × 1080',
                    ratio: 16 / 9,
                    onTap: () {
                      StudioHaptics.selection();
                      _createNewProject(width: 1920, height: 1080);
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: _quickStartTile(
                    title: 'Emblem 1:1',
                    subtitle: '1080 × 1080',
                    ratio: 1.0,
                    onTap: () {
                      StudioHaptics.selection();
                      _createNewProject(width: 1080, height: 1080);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _quickStartTile(
                    title: 'Import File',
                    subtitle: '.svg / .svgb',
                    icon: Icons.folder_open_rounded,
                    accent: StudioTheme.accentAmberBright,
                    onTap: () {
                      StudioHaptics.selection();
                      _importFile();
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickStartTile({
    required String title,
    required String subtitle,
    double? ratio,
    IconData? icon,
    Color accent = StudioTheme.accentCyanBright,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(StudioRadius.card),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: StudioTheme.glassElevatedFill,
          borderRadius: BorderRadius.circular(StudioRadius.card),
          border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
        ),
        child: Row(
          children: [
            Container(
              width: 34,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: StudioTheme.obsidianVoid,
                borderRadius: BorderRadius.circular(7),
                border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
              ),
              child: icon != null
                  ? Icon(icon, size: 15, color: accent)
                  : AspectRatio(
                      aspectRatio: (ratio ?? 1.0).clamp(0.5, 1.9),
                      child: Container(
                        margin: const EdgeInsets.all(5),
                        decoration: BoxDecoration(
                          color: accent.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(2),
                          border: Border.all(color: accent.withValues(alpha: 0.75), width: 1.0),
                        ),
                      ),
                    ),
            ),
            const SizedBox(width: 9),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    title,
                    style: StudioText.label.copyWith(fontSize: 12),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: StudioText.monoSmall.copyWith(
                      color: StudioTheme.textMuted,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVisualTemplateShelf() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 4),
            child: Text('Studio Templates', style: StudioText.sectionHeader),
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 162,
            child: ListView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              children: [
                // 1. Guided Animation Lab Visual Showcase Card
                _buildTemplatePreviewCard(
                  title: 'Guided Animation Lab',
                  subtitle: '6-step interactive walkthrough',
                  tag: 'Interactive',
                  previewDoc: _guidedLabPreviewDoc,
                  isFeatured: true,
                  onTap: _startGuidedAnimationLab,
                ),
                const SizedBox(width: 14),

                // 2. Sample Animation Template Visual Showcase Cards
                for (final sample in SampleProjectsCatalog.templates)
                  Padding(
                    padding: const EdgeInsets.only(right: 14),
                    child: _buildTemplatePreviewCard(
                      title: sample.title,
                      subtitle: sample.tag,
                      tag: sample.tag.split(' ').first,
                      previewDoc: _templatePreviewDocs[sample.id]!,
                      isFeatured: false,
                      onTap: () => _launchSampleTemplate(sample),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTemplatePreviewCard({
    required String title,
    required String subtitle,
    required String tag,
    required Document previewDoc,
    required bool isFeatured,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: () {
        StudioHaptics.selection();
        onTap();
      },
      borderRadius: BorderRadius.circular(StudioRadius.island),
      child: GlassPod(
        width: 232,
        height: 160,
        borderRadius: StudioRadius.island,
        enableBlur: false,
        padding: const EdgeInsets.all(9),
        tintColor: isFeatured ? StudioTheme.glassCoralTint : null,
        rimColor: isFeatured
            ? StudioTheme.accentAmber.withValues(alpha: 0.45)
            : StudioTheme.glassRimBorder,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Generous Live Vector Preview Stage
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: previewDoc.background != null
                      ? Color(previewDoc.background!.value)
                      : StudioTheme.obsidianVoid,
                  borderRadius: BorderRadius.circular(StudioRadius.card),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                clipBehavior: Clip.hardEdge,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(8),
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: previewDoc.width,
                          height: previewDoc.height,
                          child: RepaintBoundary(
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
                      ),
                    ),
                    Positioned(
                      top: 6,
                      right: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: StudioTheme.obsidianSurface.withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(StudioRadius.chip),
                          border: Border.all(
                            color: isFeatured
                                ? StudioTheme.accentAmber.withValues(alpha: 0.45)
                                : StudioTheme.glassRimSubtle,
                            width: 0.7,
                          ),
                        ),
                        child: Text(
                          tag,
                          style: StudioText.caption.copyWith(
                            fontSize: 9.5,
                            color: isFeatured
                                ? StudioTheme.accentAmberBright
                                : StudioTheme.textSecondary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 3),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: StudioText.label.copyWith(fontSize: 12.5),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: StudioText.caption.copyWith(
                      color: isFeatured ? StudioTheme.accentAmberBright : StudioTheme.textMuted,
                      fontSize: 10.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: GlassPod(
        width: 360,
        borderRadius: StudioRadius.island,
        enableBlur: false,
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: StudioTheme.accentCyanSurface,
                shape: BoxShape.circle,
                border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
              ),
              child: const StudioIcon(
                StudioIconType.pen,
                size: 26,
                color: StudioTheme.accentCyanBright,
              ),
            ),
            const SizedBox(height: 16),
            const Text('No drawings yet', style: StudioText.screenTitle),
            const SizedBox(height: 6),
            Text(
              'Create a new file or launch a template above to start illustrating.',
              textAlign: TextAlign.center,
              style: StudioText.caption.copyWith(fontSize: 12.5),
            ),
            const SizedBox(height: 20),
            SizedBox(
              height: 40,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: StudioTheme.accentAmber,
                  foregroundColor: StudioTheme.obsidianVoid,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(StudioRadius.control),
                  ),
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                ),
                icon: const Icon(Icons.add_rounded, size: 17),
                label: Text(
                  'New File',
                  style: StudioText.label.copyWith(
                    color: StudioTheme.obsidianVoid,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => _createNewProject(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sortChip(String label, _ProjectSortMode mode) {
    final active = _sortMode == mode;
    return GestureDetector(
      onTap: () {
        StudioHaptics.selection();
        setState(() => _sortMode = mode);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: active ? StudioTheme.accentCyanSurface : Colors.transparent,
          borderRadius: BorderRadius.circular(StudioRadius.chip),
        ),
        child: Text(
          label,
          style: StudioText.caption.copyWith(
            fontSize: 11,
            color: active ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
            fontWeight: active ? FontWeight.w600 : FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _viewModeBtn({
    required IconData icon,
    required String tooltip,
    required bool active,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(StudioRadius.chip),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 140),
          width: 28,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: active ? StudioTheme.accentCyanSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(StudioRadius.chip),
          ),
          child: Icon(
            icon,
            size: 15,
            color: active ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
          ),
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // D1: LEFT FLOATING WORKSPACE RAIL & FULL TEMPLATES BROWSER
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildWorkspaceSidebar({
    required int totalCount,
    required int animatedCount,
    required int staticCount,
  }) {
    final templatesCount = SampleProjectsCatalog.templates.length + 1;
    return GlassPod(
      width: 212,
      borderRadius: StudioRadius.island,
      enableBlur: false,
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Brand Identity (Hero target on tablet landscape)
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 2, 4, 14),
            child: Row(
              children: [
                Hero(
                  tag: 'studio_brand_mark',
                  child: Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: StudioTheme.accentCyanSurface,
                      borderRadius: BorderRadius.circular(StudioRadius.control),
                      border: Border.all(
                        color: StudioTheme.accentCyan.withValues(alpha: 0.4),
                        width: 0.9,
                      ),
                    ),
                    child: const StudioIcon(
                      StudioIconType.brandMark,
                      color: StudioTheme.accentCyanBright,
                      size: 18,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('SVG Builder', style: StudioText.screenTitle),
                      Text(
                        'PRO STUDIO',
                        style: StudioText.caption.copyWith(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: StudioTheme.accentAmberBright,
                          letterSpacing: 1.0,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          const Divider(height: 1, color: StudioTheme.glassRimSubtle),
          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: Text(
              'WORKSPACE',
              style: StudioText.caption.copyWith(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: StudioTheme.textMuted,
                letterSpacing: 1.1,
              ),
            ),
          ),
          _sidebarNavItem(
            label: 'All Files',
            count: totalCount,
            icon: Icons.folder_copy_outlined,
            filter: _DashboardFilter.all,
          ),
          _sidebarNavItem(
            label: 'Animated',
            count: animatedCount,
            studioIcon: StudioIconType.keyframe,
            accent: StudioTheme.accentAmberBright,
            filter: _DashboardFilter.animated,
          ),
          _sidebarNavItem(
            label: 'Static Vectors',
            count: staticCount,
            studioIcon: StudioIconType.pen,
            filter: _DashboardFilter.staticOnly,
          ),
          _sidebarNavItem(
            label: 'Templates',
            count: templatesCount,
            icon: Icons.auto_awesome_mosaic_outlined,
            filter: _DashboardFilter.templates,
          ),

          const SizedBox(height: 14),
          const Divider(height: 1, color: StudioTheme.glassRimSubtle),
          const SizedBox(height: 12),

          Padding(
            padding: const EdgeInsets.fromLTRB(8, 0, 8, 6),
            child: Text(
              'QUICK ACTIONS',
              style: StudioText.caption.copyWith(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                color: StudioTheme.textMuted,
                letterSpacing: 1.1,
              ),
            ),
          ),
          _sidebarActionItem(
            label: 'Artboard Presets',
            icon: Icons.aspect_ratio_rounded,
            onTap: _showPresetPicker,
          ),
          _sidebarActionItem(
            label: 'Import .svg / .svgb',
            icon: Icons.folder_open_rounded,
            onTap: _importFile,
          ),

          const Spacer(),

          // Bottom Guided Lab & Shortcuts Card
          ValueListenableBuilder<bool>(
            valueListenable: StudioTourService.instance.hasCompletedNotifier,
            builder: (context, completed, _) {
              return Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: StudioTheme.glassRecessedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.card),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const StudioIcon(
                          StudioIconType.tourCompass,
                          size: 14,
                          color: StudioTheme.accentCyanBright,
                        ),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            completed ? 'Guided Lab Done' : 'Guided Lab',
                            style: StudioText.label.copyWith(fontSize: 11.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    InkWell(
                      onTap: _startGuidedAnimationLab,
                      borderRadius: BorderRadius.circular(StudioRadius.chip),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: StudioTheme.accentCyanSurface,
                          borderRadius: BorderRadius.circular(StudioRadius.chip),
                          border: Border.all(
                            color: StudioTheme.accentCyan.withValues(alpha: 0.45),
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          completed ? 'Replay Tour' : 'Start 6-Step Tour',
                          style: StudioText.caption.copyWith(
                            color: StudioTheme.accentCyanBright,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    InkWell(
                      onTap: () => OnboardingGuideDialog.show(context),
                      borderRadius: BorderRadius.circular(StudioRadius.chip),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.help_outline_rounded, size: 13, color: StudioTheme.textMuted),
                            const SizedBox(width: 5),
                            Flexible(
                              child: Text(
                                'Gestures & Keys',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: StudioText.caption.copyWith(
                                  color: StudioTheme.textSecondary,
                                  fontSize: 10.5,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _sidebarNavItem({
    required String label,
    required int count,
    IconData? icon,
    StudioIconType? studioIcon,
    Color accent = StudioTheme.accentCyanBright,
    required _DashboardFilter filter,
  }) {
    final active = _activeFilter == filter;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: () {
          StudioHaptics.selection();
          setState(() {
            _activeFilter = filter;
            if (filter == _DashboardFilter.templates && _isSelectionMode) {
              _isSelectionMode = false;
              _selectedProjectIds.clear();
            }
          });
        },
        borderRadius: BorderRadius.circular(StudioRadius.control),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
          decoration: BoxDecoration(
            color: active ? accent.withValues(alpha: 0.14) : Colors.transparent,
            borderRadius: BorderRadius.circular(StudioRadius.control),
            border: Border.all(
              color: active ? accent.withValues(alpha: 0.42) : Colors.transparent,
              width: 0.9,
            ),
          ),
          child: Row(
            children: [
              if (studioIcon != null)
                StudioIcon(
                  studioIcon,
                  size: 14,
                  color: active ? accent : StudioTheme.textSecondary,
                )
              else
                Icon(
                  icon ?? Icons.folder_outlined,
                  size: 15,
                  color: active ? accent : StudioTheme.textSecondary,
                ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  style: StudioText.label.copyWith(
                    fontSize: 12.5,
                    color: active ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: active ? accent.withValues(alpha: 0.18) : StudioTheme.glassRecessedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.chip),
                ),
                child: Text(
                  '$count',
                  style: StudioText.monoSmall.copyWith(
                    fontSize: 10,
                    color: active ? accent : StudioTheme.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sidebarActionItem({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: InkWell(
        onTap: () {
          StudioHaptics.selection();
          onTap();
        },
        borderRadius: BorderRadius.circular(StudioRadius.control),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Row(
            children: [
              Icon(icon, size: 15, color: StudioTheme.textSecondary),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  label,
                  style: StudioText.label.copyWith(
                    fontSize: 12,
                    color: StudioTheme.textSecondary,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _compactFilterChip(String label, int count, _DashboardFilter filter) {
    final active = _activeFilter == filter;
    return InkWell(
      onTap: () {
        StudioHaptics.selection();
        setState(() {
          _activeFilter = filter;
          if (filter == _DashboardFilter.templates && _isSelectionMode) {
            _isSelectionMode = false;
            _selectedProjectIds.clear();
          }
        });
      },
      borderRadius: BorderRadius.circular(StudioRadius.pill),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
        decoration: BoxDecoration(
          color: active ? StudioTheme.accentCyanSurface : StudioTheme.glassElevatedFill,
          borderRadius: BorderRadius.circular(StudioRadius.pill),
          border: Border.all(
            color: active ? StudioTheme.accentCyan : StudioTheme.glassRimSubtle,
            width: 0.8,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: StudioText.caption.copyWith(
                color: active ? StudioTheme.accentCyanBright : StudioTheme.textSecondary,
                fontWeight: active ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '$count',
              style: StudioText.monoSmall.copyWith(
                fontSize: 10,
                color: active ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFullTemplatesBrowser() {
    final items = <({
      String title,
      String subtitle,
      String tag,
      Document previewDoc,
      bool isFeatured,
      VoidCallback onTap,
    })>[
      (
        title: 'Guided Animation Lab',
        subtitle: '6-step interactive walkthrough',
        tag: 'Interactive',
        previewDoc: _guidedLabPreviewDoc,
        isFeatured: true,
        onTap: _startGuidedAnimationLab,
      ),
      for (final sample in SampleProjectsCatalog.templates)
        (
          title: sample.title,
          subtitle: sample.tag,
          tag: sample.tag.split(' ').first,
          previewDoc: _templatePreviewDocs[sample.id]!,
          isFeatured: false,
          onTap: () => _launchSampleTemplate(sample),
        ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth >= 1120 ? 4 : (constraints.maxWidth >= 680 ? 3 : 2);
        return CustomScrollView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          slivers: [
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.fromLTRB(18, 6, 18, 12),
                child: Text('Studio Templates Gallery', style: StudioText.sectionHeader),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(14, 0, 16, 24),
              sliver: SliverGrid(
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.32,
                ),
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final item = items[index];
                    return _buildTemplatePreviewCard(
                      title: item.title,
                      subtitle: item.subtitle,
                      tag: item.tag,
                      previewDoc: item.previewDoc,
                      isFeatured: item.isFeatured,
                      onTap: item.onTap,
                    );
                  },
                  childCount: items.length,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  // ───────────────────────────────────────────────────────────────────────────
  // D2: FLOATING SMOKED-GLASS BATCH ACTION BAR
  // ───────────────────────────────────────────────────────────────────────────

  Widget _buildBatchActionBar(List<Project> visibleProjects) {
    final count = _selectedProjectIds.length;
    final allSelected =
        visibleProjects.isNotEmpty && visibleProjects.every((p) => _selectedProjectIds.contains(p.id));

    return GlassPod(
      height: 50,
      borderRadius: StudioRadius.pill,
      enableBlur: false,
      rimColor: StudioTheme.accentCyan.withValues(alpha: 0.45),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
            decoration: BoxDecoration(
              color: StudioTheme.accentCyanSurface,
              borderRadius: BorderRadius.circular(StudioRadius.pill),
            ),
            child: Text(
              '$count selected',
              style: StudioText.monoSmall.copyWith(
                color: StudioTheme.accentCyanBright,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              StudioHaptics.selection();
              setState(() {
                if (allSelected) {
                  _selectedProjectIds.clear();
                } else {
                  _selectedProjectIds.addAll(visibleProjects.map((p) => p.id));
                }
              });
            },
            child: Text(
              allSelected ? 'Clear' : 'Select All',
              style: StudioText.label.copyWith(color: StudioTheme.textSecondary),
            ),
          ),
          Container(
            width: 1,
            height: 18,
            margin: const EdgeInsets.symmetric(horizontal: 4),
            color: StudioTheme.glassRimSubtle,
          ),
          TextButton.icon(
            onPressed: count > 0 ? _batchDuplicateSelected : null,
            icon: const Icon(Icons.copy_rounded, size: 15),
            label: const Text('Duplicate'),
            style: TextButton.styleFrom(
              foregroundColor: StudioTheme.textPrimary,
              disabledForegroundColor: StudioTheme.textMuted,
            ),
          ),
          TextButton.icon(
            onPressed: count > 0 ? _batchDeleteSelected : null,
            icon: const Icon(Icons.delete_outline_rounded, size: 15),
            label: const Text('Delete'),
            style: TextButton.styleFrom(
              foregroundColor: StudioTheme.dangerCrimson,
              disabledForegroundColor: StudioTheme.textMuted,
            ),
          ),
          const SizedBox(width: 6),
          SizedBox(
            height: 32,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: StudioTheme.accentCyan,
                foregroundColor: StudioTheme.textPrimary,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(StudioRadius.pill),
                ),
              ),
              onPressed: _exitSelectionMode,
              child: const Text('Done', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectListTile(Project project) {
    final summary = _summaries[project.id];
    final docW = summary?.width ?? 1024.0;
    final docH = summary?.height ?? 768.0;
    final elementCount = summary?.elementCount ?? 0;
    final previewDoc = summary?.document;
    final updatedStr = _formatTimestamp(project.updatedAt);
    final isSelected = _selectedProjectIds.contains(project.id);

    return InkWell(
      onTap: () => _isSelectionMode ? _toggleProjectSelected(project.id) : _openProject(project),
      onLongPress: () => _enterSelectionMode(project.id),
      borderRadius: BorderRadius.circular(StudioRadius.card),
      child: GlassPod(
        height: 68,
        borderRadius: StudioRadius.card,
        enableBlur: false,
        tintColor: isSelected ? StudioTheme.glassIndigoTint : null,
        rimColor: isSelected ? StudioTheme.accentCyanBright : StudioTheme.glassRimBorder,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        child: Row(
          children: [
            if (_isSelectionMode) ...[
              Icon(
                isSelected ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                size: 20,
                color: isSelected ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
              ),
              const SizedBox(width: 10),
            ],
            // Mini Live Vector Artboard Thumbnail
            Container(
              width: 68,
              height: 50,
              decoration: BoxDecoration(
                color: StudioTheme.glassRecessedFill,
                borderRadius: BorderRadius.circular(StudioRadius.chip),
                border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
              ),
              clipBehavior: Clip.antiAlias,
              child: previewDoc != null && elementCount > 0
                  ? Padding(
                      padding: const EdgeInsets.all(4),
                      child: FittedBox(
                        fit: BoxFit.contain,
                        child: SizedBox(
                          width: docW,
                          height: docH,
                          child: RepaintBoundary(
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
                      ),
                    )
                  : const Center(
                      child: StudioIcon(
                        StudioIconType.brandMark,
                        size: 18,
                        color: StudioTheme.textMuted,
                      ),
                    ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    project.name,
                    style: StudioText.label.copyWith(fontSize: 13),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    '${docW.toInt()}×${docH.toInt()}  ·  $elementCount layers  ·  $updatedStr',
                    style: StudioText.monoSmall.copyWith(
                      color: StudioTheme.textMuted,
                      fontSize: 10.5,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, size: 18, color: StudioTheme.textSecondary),
              color: StudioTheme.obsidianElevated,
              onSelected: (val) {
                if (val == 'rename') _renameProject(project);
                if (val == 'duplicate') _duplicateProject(project);
                if (val == 'delete') _deleteProject(project);
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'rename', child: Text('Rename')),
                PopupMenuItem(value: 'duplicate', child: Text('Duplicate')),
                PopupMenuItem(
                  value: 'delete',
                  child: Text('Delete', style: TextStyle(color: StudioTheme.dangerCrimson)),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNewCanvasGhostCard() {
    return InkWell(
      onTap: () {
        StudioHaptics.selection();
        _createNewProject();
      },
      borderRadius: BorderRadius.circular(StudioRadius.island),
      child: GlassPod(
        borderRadius: StudioRadius.island,
        enableBlur: false,
        rimColor: StudioTheme.accentCyan.withValues(alpha: 0.32),
        padding: const EdgeInsets.all(14),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 48,
              height: 48,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: StudioTheme.accentCyanSurface,
                shape: BoxShape.circle,
                border: Border.all(
                  color: StudioTheme.accentCyan.withValues(alpha: 0.45),
                  width: 1.0,
                ),
              ),
              child: const Icon(
                Icons.add_rounded,
                size: 24,
                color: StudioTheme.accentCyanBright,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'New Vector Canvas',
              style: StudioText.body.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              'Blank 1024×768 · 120Hz Stage',
              style: StudioText.monoSmall.copyWith(color: StudioTheme.textMuted),
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () {
                StudioHaptics.selection();
                _showPresetPicker();
              },
              borderRadius: BorderRadius.circular(StudioRadius.pill),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: StudioTheme.glassElevatedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.pill),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: Text(
                  'Choose Preset...',
                  style: StudioText.caption.copyWith(
                    color: StudioTheme.accentCyanBright,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBlankArtboardPreview(double docW, double docH) {
    return Container(
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF17191F), Color(0xFF111216)],
        ),
        border: Border.all(
          color: StudioTheme.glassRimSubtle,
          width: 0.8,
        ),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const StudioIcon(
              StudioIconType.pen,
              size: 20,
              color: StudioTheme.textMuted,
            ),
            const SizedBox(height: 6),
            Text(
              '${docW.toInt()} × ${docH.toInt()}',
              style: StudioText.monoSmall.copyWith(
                color: StudioTheme.textMuted.withValues(alpha: 0.75),
                fontSize: 9.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedPillBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianSurface.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(StudioRadius.chip),
        border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const StudioIcon(
            StudioIconType.keyframe,
            size: 9,
            color: StudioTheme.accentAmber,
          ),
          const SizedBox(width: 5),
          Text(
            'Animated',
            style: StudioText.caption.copyWith(
              fontSize: 9.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStudioStatusFooter(int totalProjects) {
    return Container(
      height: 34,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        color: Color(0xCC0D0E12),
        border: Border(
          top: BorderSide(color: StudioTheme.glassRimSubtle, width: 0.8),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: const BoxDecoration(
              color: StudioTheme.successEmerald,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '$totalProjects ${totalProjects == 1 ? 'Project' : 'Projects'}  •  120Hz Impeller Vector Engine  •  S Pen Ready',
            style: StudioText.monoSmall.copyWith(
              color: StudioTheme.textMuted,
              fontSize: 10.5,
            ),
            overflow: TextOverflow.ellipsis,
          ),
          const Spacer(),
          InkWell(
            onTap: () => OnboardingGuideDialog.show(context),
            borderRadius: BorderRadius.circular(StudioRadius.chip),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Text(
                'Gestures & Shortcuts',
                style: StudioText.caption.copyWith(
                  color: StudioTheme.textSecondary,
                  fontSize: 10.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectCard(Project project) {
    final summary = _summaries[project.id];
    final docW = summary?.width ?? 1024.0;
    final docH = summary?.height ?? 768.0;
    final elementCount = summary?.elementCount ?? 0;
    final previewDoc = summary?.document;
    final updatedStr = _formatTimestamp(project.updatedAt);
    final isSelected = _selectedProjectIds.contains(project.id);

    return InkWell(
      onTap: () => _isSelectionMode ? _toggleProjectSelected(project.id) : _openProject(project),
      onLongPress: () => _enterSelectionMode(project.id),
      borderRadius: BorderRadius.circular(StudioRadius.island),
      child: GlassPod(
        borderRadius: StudioRadius.island,
        enableBlur: false,
        tintColor: isSelected ? StudioTheme.glassIndigoTint : null,
        rimColor: isSelected ? StudioTheme.accentCyanBright : StudioTheme.glassRimBorder,
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Live Vector Miniature Artboard Preview Area
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: StudioTheme.glassRecessedFill,
                  borderRadius: BorderRadius.circular(StudioRadius.card),
                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: AspectRatio(
                        aspectRatio: (docW / docH).clamp(0.5, 2.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: previewDoc?.background != null
                                ? Color(previewDoc!.background!.value)
                                : StudioTheme.obsidianSurface,
                            borderRadius: BorderRadius.circular(StudioRadius.pill),
                          ),
                          clipBehavior: Clip.hardEdge,
                          child: previewDoc != null && elementCount > 0
                              ? FittedBox(
                                  fit: BoxFit.contain,
                                  child: SizedBox(
                                    width: docW,
                                    height: docH,
                                    child: CustomPaint(
                                      painter: DocumentPainter(
                                        document: previewDoc,
                                        showArtboardFrame: false,
                                        drawSelectionHandles: false,
                                        clipToArtboard: true,
                                      ),
                                    ),
                                  ),
                                )
                              : _buildBlankArtboardPreview(docW, docH),
                        ),
                      ),
                    ),

                    // Batch Selection Checkmark Badge (Top Left)
                    if (_isSelectionMode)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: isSelected
                                ? StudioTheme.accentCyan
                                : StudioTheme.obsidianVoid.withValues(alpha: 0.78),
                            shape: BoxShape.circle,
                            border: Border.all(
                              color: isSelected
                                  ? StudioTheme.accentCyanBright
                                  : StudioTheme.glassRimBorder,
                              width: 1.2,
                            ),
                          ),
                          child: isSelected
                              ? const Icon(Icons.check_rounded, size: 14, color: Colors.white)
                              : null,
                        ),
                      ),

                    // Smoked-Glass Animated Badge (Top Right)
                    if (previewDoc != null && previewDoc.animations.isNotEmpty)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: _buildAnimatedPillBadge(),
                      ),
                  ],
                ),
              ),
            ),

            // Card Footer
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 10, 0, 2),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          style: StudioText.body.copyWith(fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${docW.toInt()}×${docH.toInt()}  •  $elementCount ${elementCount == 1 ? 'layer' : 'layers'}  •  $updatedStr',
                          style: StudioText.monoSmall.copyWith(color: StudioTheme.textMuted),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_horiz_rounded, size: 18, color: StudioTheme.textSecondary),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    onSelected: (val) {
                      switch (val) {
                        case 'open':
                          _openProject(project);
                        case 'duplicate':
                          _duplicateProject(project);
                        case 'rename':
                          _renameProject(project);
                        case 'delete':
                          _deleteProject(project);
                      }
                    },
                    itemBuilder: (context) => [
                      const PopupMenuItem(value: 'open', child: Row(children: [Icon(Icons.edit_outlined, size: 15), SizedBox(width: 8), Text('Open')])),
                      const PopupMenuItem(value: 'duplicate', child: Row(children: [Icon(Icons.copy_rounded, size: 15), SizedBox(width: 8), Text('Duplicate')])),
                      const PopupMenuItem(value: 'rename', child: Row(children: [Icon(Icons.title_rounded, size: 15), SizedBox(width: 8), Text('Rename')])),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete_outline_rounded, size: 15, color: StudioTheme.dangerCrimson),
                            SizedBox(width: 8),
                            Text('Delete', style: TextStyle(color: StudioTheme.dangerCrimson)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _formatTimestamp(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return '${dt.month}/${dt.day}/${dt.year}';
  }
}

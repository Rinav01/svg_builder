import 'package:flutter/material.dart';
import '../core/core.dart';
import '../render/document_painter.dart';
import '../services/compute_isolate_service.dart';
import '../services/database/database.dart';
import '../services/file_storage_service.dart';
import '../services/studio_tour_service.dart';
import 'editor_screen.dart';
import 'intro_engine_screen.dart';
import 'onboarding_guide_dialog.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_icons.dart';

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
  const HomeScreen({super.key, this.database});

  final AppDatabase? database;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final AppDatabase _database;
  String _searchQuery = '';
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
    _loadProjects();
  }

  @override
  void dispose() {
    if (widget.database == null) {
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
          return AlertDialog(
            backgroundColor: StudioTheme.obsidianElevated,
            title: const Text(
              'New Artboard Preset',
              style: TextStyle(color: StudioTheme.textPrimary, fontSize: 15, fontWeight: FontWeight.w600),
            ),
            content: SizedBox(
              width: 400,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Canvas Background Choice (Dark Studio vs Light Paper)
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: StudioTheme.obsidianVoid,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => darkCanvas = true),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: darkCanvas ? StudioTheme.obsidianSurface : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Carbon Graphite (#121317)',
                                style: TextStyle(
                                  color: darkCanvas ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: darkCanvas ? FontWeight.w600 : FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setModalState(() => darkCanvas = false),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 7),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: !darkCanvas ? StudioTheme.obsidianSurface : Colors.transparent,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                'Light Paper (#F8FAFC)',
                                style: TextStyle(
                                  color: !darkCanvas ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                                  fontSize: 11.5,
                                  fontWeight: !darkCanvas ? FontWeight.w600 : FontWeight.w400,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final preset in _presets)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: InkWell(
                        onTap: () => Navigator.pop(context, preset),
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                          decoration: BoxDecoration(
                            color: StudioTheme.obsidianSurface,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(7),
                                decoration: BoxDecoration(
                                  color: StudioTheme.obsidianVoid,
                                  borderRadius: BorderRadius.circular(7),
                                ),
                                child: Icon(preset.icon, color: StudioTheme.accentCyanBright, size: 18),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      preset.title,
                                      style: const TextStyle(
                                        color: StudioTheme.textPrimary,
                                        fontSize: 12.5,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      preset.subtitle,
                                      style: const TextStyle(
                                        color: StudioTheme.textSecondary,
                                        fontSize: 11,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right, color: StudioTheme.textMuted, size: 18),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel', style: TextStyle(color: StudioTheme.textSecondary)),
              ),
            ],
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
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to import: $e')),
        );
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

  @override
  Widget build(BuildContext context) {
    final filtered = _projects.where((p) {
      if (_searchQuery.isEmpty) return true;
      return p.name.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      backgroundColor: StudioTheme.obsidianVoid,
      appBar: AppBar(
        toolbarHeight: 52,
        backgroundColor: StudioTheme.obsidianSurface,
        foregroundColor: StudioTheme.textPrimary,
        elevation: 0,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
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
            const SizedBox(width: 10),
            const Text('SVG Builder', style: StudioText.screenTitle),
          ],
        ),
        actions: [
          // Search input
          SizedBox(
            width: 200,
            height: 32,
            child: TextField(
              style: const TextStyle(color: StudioTheme.textPrimary, fontSize: 12.5),
              decoration: InputDecoration(
                filled: true,
                fillColor: StudioTheme.obsidianElevated,
                hintText: 'Search files...',
                hintStyle: const TextStyle(color: StudioTheme.textMuted, fontSize: 12),
                prefixIcon: const Icon(Icons.search, size: 15, color: StudioTheme.textMuted),
                contentPadding: const EdgeInsets.symmetric(horizontal: 10),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                  borderSide: const BorderSide(color: StudioTheme.accentCyan, width: 1.2),
                ),
              ),
              onChanged: (val) => setState(() => _searchQuery = val),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.folder_open_outlined, size: 18, color: StudioTheme.textSecondary),
            tooltip: 'Import SVG or .svgb',
            visualDensity: VisualDensity.compact,
            onPressed: _importFile,
          ),
          IconButton(
            icon: const Icon(Icons.help_outline, size: 18, color: StudioTheme.textSecondary),
            tooltip: 'Tablet Gestures Guide',
            visualDensity: VisualDensity.compact,
            onPressed: () => OnboardingGuideDialog.show(context),
          ),
          const SizedBox(width: 6),
          // Dedicated "Take Guided Tour" Universal Button
          ValueListenableBuilder<bool>(
            valueListenable: StudioTourService.instance.hasCompletedNotifier,
            builder: (context, completed, _) {
              return FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  backgroundColor: completed
                      ? StudioTheme.glassElevatedFill
                      : StudioTheme.accentCyanSurface,
                  foregroundColor: StudioTheme.textPrimary,
                  side: BorderSide(
                    color: completed ? StudioTheme.glassRimSubtle : StudioTheme.accentCyan,
                    width: 0.9,
                  ),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                  padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
                  minimumSize: Size.zero,
                ),
                icon: Icon(
                  completed ? Icons.replay_rounded : Icons.explore_outlined,
                  size: 14,
                  color: StudioTheme.accentCyanBright,
                ),
                label: Text(
                  completed ? 'Replay Guided Tour' : 'Take Guided Tour',
                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                ),
                onPressed: _startGuidedAnimationLab,
              );
            },
          ),
          const SizedBox(width: 6),
          FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: StudioTheme.obsidianElevated,
              foregroundColor: StudioTheme.textPrimary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
            ),
            onPressed: _showPresetPicker,
            child: const Text('Presets', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500)),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: StudioTheme.accentAmber,
              foregroundColor: StudioTheme.obsidianVoid,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              minimumSize: Size.zero,
            ),
            icon: const Icon(Icons.add, size: 16),
            label: const Text(
              'New File',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            onPressed: () => _createNewProject(),
          ),
          const SizedBox(width: 16),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: StudioTheme.accentAmber))
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildVisualTemplateShelf(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 4),
                  child: Row(
                    children: [
                      Text(
                        'Recent Files (${filtered.length})',
                        style: const TextStyle(
                          color: StudioTheme.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: filtered.isEmpty
                      ? _buildEmptyState()
                      : _buildProjectGrid(filtered),
                ),
              ],
            ),
    );
  }

  Widget _buildVisualTemplateShelf() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      decoration: const BoxDecoration(
        color: StudioTheme.obsidianSurface,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Start with a Studio Template',
                style: TextStyle(
                  color: StudioTheme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              InkWell(
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => IntroEngineScreen(database: _database),
                    ),
                  );
                },
                borderRadius: BorderRadius.circular(5),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.play_circle_outline, size: 13, color: StudioTheme.accentCyanBright),
                      SizedBox(width: 5),
                      Text(
                        '120Hz Intro Showcase',
                        style: TextStyle(
                          color: StudioTheme.accentCyanBright,
                          fontSize: 11.5,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                // 1. Guided Animation Lab Visual Card
                _buildTemplatePreviewCard(
                  title: 'Guided Animation Lab',
                  subtitle: '6-step interactive walkthrough',
                  previewDoc: _guidedLabPreviewDoc,
                  isFeatured: true,
                  onTap: _startGuidedAnimationLab,
                ),
                const SizedBox(width: 12),

                // 2. Sample Animation Template Visual Cards
                for (final sample in SampleProjectsCatalog.templates)
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: _buildTemplatePreviewCard(
                      title: sample.title,
                      subtitle: sample.tag,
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
    required Document previewDoc,
    required bool isFeatured,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: GlassPod(
        width: 245,
        height: 70,
        borderRadius: 12,
        enableBlur: false,
        padding: const EdgeInsets.all(8),
        tintColor: isFeatured ? StudioTheme.glassCoralTint : null,
        rimColor: isFeatured ? StudioTheme.accentAmber.withValues(alpha: 0.45) : StudioTheme.glassRimBorder,
        child: Row(
          children: [
            // Miniature Live Vector Preview Thumbnail
            AspectRatio(
              aspectRatio: 4 / 3,
              child: Container(
                decoration: BoxDecoration(
                  color: previewDoc.background != null
                      ? Color(previewDoc.background!.value)
                      : StudioTheme.obsidianSurface,
                  borderRadius: BorderRadius.circular(7),
                ),
                clipBehavior: Clip.hardEdge,
                child: FittedBox(
                  fit: BoxFit.contain,
                  child: SizedBox(
                    width: previewDoc.width,
                    height: previewDoc.height,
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
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: StudioTheme.textPrimary,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: TextStyle(
                      color: isFeatured ? StudioTheme.accentAmberBright : StudioTheme.textMuted,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w500,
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
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: StudioTheme.obsidianSurface,
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.draw_outlined, size: 44, color: StudioTheme.accentCyan),
          ),
          const SizedBox(height: 16),
          const Text(
            'No drawings yet',
            style: TextStyle(color: StudioTheme.textPrimary, fontSize: 16, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          const Text(
            'Create a new file or launch a template above to start illustrating.',
            style: TextStyle(color: StudioTheme.textSecondary, fontSize: 12.5),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: StudioTheme.accentAmber,
              foregroundColor: StudioTheme.obsidianVoid,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
            ),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('New File', style: TextStyle(fontWeight: FontWeight.w700)),
            onPressed: () => _createNewProject(),
          ),
        ],
      ),
    );
  }

  Widget _buildProjectGrid(List<Project> projects) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cols = constraints.maxWidth > 1100 ? 4 : (constraints.maxWidth > 750 ? 3 : 2);

        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 16,
            mainAxisSpacing: 16,
            childAspectRatio: 1.18,
          ),
          itemCount: projects.length,
          itemBuilder: (context, index) {
            final project = projects[index];
            return _buildProjectCard(project);
          },
        );
      },
    );
  }

  Widget _buildProjectCard(Project project) {
    final summary = _summaries[project.id];
    final docW = summary?.width ?? 1024.0;
    final docH = summary?.height ?? 768.0;
    final elementCount = summary?.elementCount ?? 0;
    final previewDoc = summary?.document;
    final updatedStr = _formatTimestamp(project.updatedAt);

    return InkWell(
      onTap: () => _openProject(project),
      borderRadius: BorderRadius.circular(14),
      child: GlassPod(
        borderRadius: 14,
        enableBlur: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Live Vector Miniature Artboard Preview Area
            Expanded(
              child: Container(
                margin: const EdgeInsets.fromLTRB(8, 8, 8, 0),
                decoration: BoxDecoration(
                  color: StudioTheme.obsidianElevated,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: AspectRatio(
                        aspectRatio: (docW / docH).clamp(0.5, 2.0),
                        child: Container(
                          decoration: BoxDecoration(
                            color: previewDoc?.background != null
                                ? Color(previewDoc!.background!.value)
                                : StudioTheme.obsidianSurface,
                            borderRadius: BorderRadius.circular(6),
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
                              : const Center(
                                  child: Icon(
                                    Icons.draw_outlined,
                                    size: 24,
                                    color: StudioTheme.textMuted,
                                  ),
                                ),
                        ),
                      ),
                    ),

                    // Subtle Animated Indicator Dot (Top Right)
                    if (previewDoc != null && previewDoc.animations.isNotEmpty)
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                          decoration: BoxDecoration(
                            color: StudioTheme.obsidianSurface,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.diamond, size: 8, color: StudioTheme.accentAmber),
                              SizedBox(width: 4),
                              Text(
                                'Animated',
                                style: TextStyle(
                                  color: StudioTheme.textSecondary,
                                  fontSize: 9.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),

            // Card Footer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          project.name,
                          style: const TextStyle(
                            color: StudioTheme.textPrimary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${docW.toInt()}×${docH.toInt()}  •  $elementCount ${elementCount == 1 ? 'layer' : 'layers'}  •  $updatedStr',
                          style: const TextStyle(color: StudioTheme.textMuted, fontSize: 10.5),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 17, color: StudioTheme.textSecondary),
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
                      const PopupMenuItem(value: 'open', child: Row(children: [Icon(Icons.edit, size: 15), SizedBox(width: 8), Text('Open')])),
                      const PopupMenuItem(value: 'duplicate', child: Row(children: [Icon(Icons.copy, size: 15), SizedBox(width: 8), Text('Duplicate')])),
                      const PopupMenuItem(value: 'rename', child: Row(children: [Icon(Icons.title, size: 15), SizedBox(width: 8), Text('Rename')])),
                      const PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, size: 15, color: StudioTheme.dangerCrimson),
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

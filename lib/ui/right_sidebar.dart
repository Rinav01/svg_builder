import 'package:flutter/material.dart';
import '../core/core.dart';
import 'editor_controller.dart';
import 'layers_panel.dart';
import 'properties_panel.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_icons.dart';

enum SidebarTab { layers, properties }

/// Sleek, Figma/Rive-inspired Inspector Sidebar (`276dp` width) with a clean
/// segmented pill switcher (`Design` | `Layers (N)`).
class RightSidebar extends StatefulWidget {
  const RightSidebar({
    super.key,
    required this.controller,
    required this.onClose,
    this.initialTab = SidebarTab.properties,
    this.width = StudioSize.inspectorWidth,
  });

  final EditorController controller;
  final VoidCallback onClose;
  final SidebarTab initialTab;
  final double? width;

  @override
  State<RightSidebar> createState() => _RightSidebarState();
}

class _RightSidebarState extends State<RightSidebar> {
  late SidebarTab _activeTab;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        var totalElements = 0;
        for (final n in widget.controller.document.walk()) {
          if (n is! GroupNode) totalElements++;
        }

        final highLoadPlaying =
            widget.controller.isPlaying && widget.controller.document.animations.length > 80;

        return GlassPod(
          width: widget.width,
          borderRadius: StudioRadius.island,
          enableBlur: !highLoadPlaying,
          child: Column(
            children: [
              // Smoked Glass Segmented Switcher Header
              Container(
                height: 54,
                padding: const EdgeInsets.fromLTRB(12, 10, 10, 8),
                color: Colors.transparent,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: StudioTheme.glassRecessedFill,
                          borderRadius: BorderRadius.circular(StudioRadius.control),
                          border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _segmentTab(
                                StudioIconType.inspector,
                                'Inspector',
                                SidebarTab.properties,
                              ),
                            ),
                            Expanded(
                              child: _segmentTab(
                                StudioIconType.layers,
                                'Layers ($totalElements)',
                                SidebarTab.layers,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16, color: StudioTheme.textMuted),
                      tooltip: 'Hide Inspector',
                      onPressed: widget.onClose,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                    ),
                  ],
                ),
              ),

              // Active Tab Content
              Expanded(
                child: _activeTab == SidebarTab.layers
                    ? LayersPanel(
                        controller: widget.controller,
                        onClose: widget.onClose,
                      )
                    : PropertiesPanel(
                        controller: widget.controller,
                        onClose: widget.onClose,
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _segmentTab(StudioIconType icon, String title, SidebarTab tab) {
    final isActive = _activeTab == tab;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _activeTab = tab),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? StudioTheme.obsidianCard : Colors.transparent,
          borderRadius: BorderRadius.circular(StudioRadius.pill),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            StudioIcon(
              icon,
              size: 13.5,
              color: isActive ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title,
                style: StudioText.label.copyWith(
                  color: isActive ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                  fontSize: 11.5,
                  fontWeight: isActive ? FontWeight.w600 : FontWeight.w500,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

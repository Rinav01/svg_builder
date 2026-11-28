import 'package:flutter/material.dart';
import '../core/core.dart';
import 'editor_controller.dart';
import 'layers_panel.dart';
import 'properties_panel.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';

enum SidebarTab { layers, properties }

/// Sleek, Figma/Rive-inspired Inspector Sidebar (`276dp` width) with a clean
/// segmented pill switcher (`Design` | `Layers (N)`).
class RightSidebar extends StatefulWidget {
  const RightSidebar({
    super.key,
    required this.controller,
    required this.onClose,
    this.initialTab = SidebarTab.properties,
    this.width = 276,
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
          borderRadius: 16,
          enableBlur: !highLoadPlaying,
          child: Column(
            children: [
              // Smoked Glass Segmented Switcher Header
              Container(
                height: 50,
                padding: const EdgeInsets.fromLTRB(10, 8, 8, 8),
                color: Colors.transparent,
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          color: StudioTheme.glassRecessedFill,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _segmentTab(
                                Icons.tune_rounded,
                                'Inspector',
                                SidebarTab.properties,
                              ),
                            ),
                            Expanded(
                              child: _segmentTab(
                                Icons.layers_outlined,
                                'Layers ($totalElements)',
                                SidebarTab.layers,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 16, color: StudioTheme.textMuted),
                      tooltip: 'Hide Inspector',
                      onPressed: widget.onClose,
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      style: IconButton.styleFrom(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                      constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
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

  Widget _segmentTab(IconData icon, String title, SidebarTab tab) {
    final isActive = _activeTab == tab;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => setState(() => _activeTab = tab),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isActive ? StudioTheme.obsidianCard : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive ? StudioTheme.accentCyanBright : StudioTheme.textMuted,
            ),
            const SizedBox(width: 5),
            Flexible(
              child: Text(
                title,
                style: TextStyle(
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

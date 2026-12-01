import 'package:flutter/material.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';
import 'widgets/studio_feedback.dart';
import 'widgets/studio_icons.dart';

/// Flagship two-pane smoked-glass Studio Gestures & Shortcuts Field Guide.
class OnboardingGuideDialog extends StatefulWidget {
  const OnboardingGuideDialog({super.key});

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.65),
      builder: (context) => const OnboardingGuideDialog(),
    );
  }

  @override
  State<OnboardingGuideDialog> createState() => _OnboardingGuideDialogState();
}

class _GuideItem {
  const _GuideItem({
    required this.badge,
    required this.title,
    required this.description,
    this.isAccent = false,
  });

  final String badge;
  final String title;
  final String description;
  final bool isAccent;
}

class _GuideSection {
  const _GuideSection({
    required this.id,
    required this.navLabel,
    required this.title,
    required this.subtitle,
    required this.accentColor,
    this.studioIcon,
    this.materialIcon,
    required this.items,
  });

  final String id;
  final String navLabel;
  final String title;
  final String subtitle;
  final Color accentColor;
  final StudioIconType? studioIcon;
  final IconData? materialIcon;
  final List<_GuideItem> items;
}

class _OnboardingGuideDialogState extends State<OnboardingGuideDialog> {
  int _selectedIndex = 0;

  static const List<_GuideSection> _sections = [
    _GuideSection(
      id: 'stylus',
      navLabel: 'S Pen & Stylus',
      title: 'S Pen & Active Stylus Inking',
      subtitle: 'Zero-latency 120Hz vector calligraphy with hardware pressure, tilt, and palm rejection.',
      accentColor: StudioTheme.accentCyanBright,
      studioIcon: StudioIconType.pen,
      items: [
        _GuideItem(
          badge: 'PRESSURE + TILT',
          title: 'Dynamic Stroke Weight',
          description: 'Press harder or tilt the S Pen to sculpt live variable-width vector paths.',
          isAccent: true,
        ),
        _GuideItem(
          badge: 'SIDE BUTTON',
          title: 'Instant Vector Eraser',
          description: 'Hold the S Pen side button or flip to the inverted tip to erase strokes immediately.',
        ),
        _GuideItem(
          badge: 'PEN-ONLY MODE',
          title: 'True Palm Rejection',
          description: 'Toggle Stylus-Only in the left tool rail to rest your palm freely while fingers pan & zoom.',
        ),
        _GuideItem(
          badge: 'STABILIZER',
          title: 'Live Curve Streamline',
          description: 'Use the Pen Stabilizer pill on canvas to adjust real-time RDP smoothing strength.',
        ),
      ],
    ),
    _GuideSection(
      id: 'gestures',
      navLabel: 'Touch Gestures',
      title: 'Multi-Touch Canvas Gestures',
      subtitle: 'Procreate-grade muscle memory controls for effortless navigation and instant undo.',
      accentColor: StudioTheme.accentAmberBright,
      materialIcon: Icons.touch_app_rounded,
      items: [
        _GuideItem(
          badge: '2-FINGER TAP',
          title: 'Instant Undo',
          description: 'Quickly tap anywhere with two fingers to undo the last edit with haptic confirmation.',
          isAccent: true,
        ),
        _GuideItem(
          badge: '3-FINGER TAP',
          title: 'Instant Redo',
          description: 'Tap anywhere with three fingers to step forward through your undo history.',
          isAccent: true,
        ),
        _GuideItem(
          badge: '2-FINGER DRAG',
          title: 'Smooth Pan & Pinch Zoom',
          description: 'Drag with two fingers to pan and pinch to zoom from 10% overview to 1000% detail.',
        ),
        _GuideItem(
          badge: 'LONG-PRESS',
          title: 'Quick Context Menu',
          description: 'Press and hold any selected vector to duplicate, reorder layers, group, or delete.',
        ),
      ],
    ),
    _GuideSection(
      id: 'motion',
      navLabel: 'Canvas & Motion',
      title: 'Animation & Workspace Controls',
      subtitle: 'Switch seamlessly between static vector illustration and 120Hz keyframe choreography.',
      accentColor: StudioTheme.accentCyanBright,
      studioIcon: StudioIconType.keyframe,
      items: [
        _GuideItem(
          badge: 'DESIGN | ANIMATE',
          title: 'Dual Studio Modes',
          description: 'Switch to Animate mode in the top pill to enable Auto-Key recording as you move shapes.',
          isAccent: true,
        ),
        _GuideItem(
          badge: 'FOCUS MODE',
          title: 'Full-Bleed Zen Canvas',
          description: 'Tap the fullscreen icon or press Tab to slide away all floating panels while sketching.',
        ),
        _GuideItem(
          badge: 'ONION SKIN',
          title: 'Temporal Ghost Frames',
          description: 'Enable Onion Skinning in the Timeline bar to inspect previous and next motion poses.',
        ),
        _GuideItem(
          badge: 'CURVE EDITOR',
          title: 'Direct Bezier Easing',
          description: 'Select any diamond keyframe and tap Curve... to drag P1/P2 cubic-bezier handles live.',
        ),
      ],
    ),
    _GuideSection(
      id: 'shortcuts',
      navLabel: 'Keyboard',
      title: 'Hardware Keyboard Shortcuts',
      subtitle: 'Accelerate precision editing when paired with a tablet keyboard cover or Bluetooth keyboard.',
      accentColor: StudioTheme.accentAmberBright,
      materialIcon: Icons.keyboard_rounded,
      items: [
        _GuideItem(
          badge: 'V · N · P · E',
          title: 'Core Drawing Tools',
          description: 'Switch instantly between Select (V), Node Edit (N), Vector Pen (P), and Eraser (E).',
          isAccent: true,
        ),
        _GuideItem(
          badge: 'R · O · T',
          title: 'Primitives & Typography',
          description: 'Activate Rectangle (R), Ellipse (O), or Text (T) without leaving the canvas.',
        ),
        _GuideItem(
          badge: 'CTRL + Z / Y / D',
          title: 'Undo, Redo & Duplicate',
          description: 'Standard creative-suite accelerators plus Ctrl+G to group and Ctrl+S to save.',
        ),
        _GuideItem(
          badge: 'ARROWS · TAB',
          title: 'Nudge & Focus Mode',
          description: 'Nudge selection by 1px (Shift+Arrow for 10px), or press Tab to toggle Zen Focus Mode.',
        ),
      ],
    ),
  ];

  void _selectSection(int index) {
    if (index == _selectedIndex) return;
    StudioHaptics.selection();
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.sizeOf(context);
    final dialogWidth = (screenSize.width - 40).clamp(340.0, 740.0);
    final dialogHeight = (screenSize.height - 48).clamp(380.0, 492.0);
    final isCompact = dialogWidth < 560;
    final section = _sections[_selectedIndex];

    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: GlassPod(
        width: dialogWidth,
        height: dialogHeight,
        borderRadius: StudioRadius.island,
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // 1. Studio Header Strip
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 14, 14),
              child: Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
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
                      size: 16,
                      color: StudioTheme.accentCyanBright,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Studio Gestures & Shortcuts',
                          style: StudioText.screenTitle,
                        ),
                        const SizedBox(height: 1),
                        Text(
                          '120Hz Tablet, S Pen & Keyboard Field Guide',
                          style: StudioText.caption.copyWith(color: StudioTheme.textMuted),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18, color: StudioTheme.textMuted),
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            const Divider(height: 1, color: StudioTheme.glassRimSubtle),

            // 2. Main Body (Two-Pane on Tablet, Top Tabs on Compact)
            Expanded(
              child: isCompact
                  ? Column(
                      children: [
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          padding: const EdgeInsets.fromLTRB(14, 10, 14, 6),
                          child: Row(
                            children: [
                              for (var i = 0; i < _sections.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(right: 8),
                                  child: _buildNavPill(i, compact: true),
                                ),
                            ],
                          ),
                        ),
                        Expanded(child: _buildDetailPane(section)),
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Left Category Rail
                        Container(
                          width: 196,
                          padding: const EdgeInsets.all(12),
                          decoration: const BoxDecoration(
                            color: Color(0x550B0C0E),
                            border: Border(
                              right: BorderSide(color: StudioTheme.glassRimSubtle, width: 0.8),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(8, 2, 8, 8),
                                child: Text(
                                  'CATEGORIES',
                                  style: StudioText.caption.copyWith(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    color: StudioTheme.textMuted,
                                    letterSpacing: 1.1,
                                  ),
                                ),
                              ),
                              for (var i = 0; i < _sections.length; i++)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 6),
                                  child: _buildNavPill(i, compact: false),
                                ),
                              const Spacer(),
                              // Subtle Pro Tip Box at bottom of sidebar
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: StudioTheme.glassRecessedFill,
                                  borderRadius: BorderRadius.circular(StudioRadius.card),
                                  border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'PRO TIP',
                                      style: StudioText.caption.copyWith(
                                        fontSize: 9.5,
                                        fontWeight: FontWeight.w700,
                                        color: StudioTheme.accentCyanBright,
                                        letterSpacing: 1.0,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Tap FIT or 1:1 in the bottom-right HUD pill anytime to recenter your artboard.',
                                      style: StudioText.caption.copyWith(
                                        fontSize: 10.5,
                                        color: StudioTheme.textSecondary,
                                        height: 1.35,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),

                        // Right Detail Pane
                        Expanded(child: _buildDetailPane(section)),
                      ],
                    ),
            ),

            // 3. Bottom Action Footer
            const Divider(height: 1, color: StudioTheme.glassRimSubtle),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                children: [
                  Text(
                    'Section ${_selectedIndex + 1} of ${_sections.length}',
                    style: StudioText.monoSmall.copyWith(color: StudioTheme.textMuted),
                  ),
                  const Spacer(),
                  if (_selectedIndex > 0)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: TextButton(
                        onPressed: () => _selectSection(_selectedIndex - 1),
                        style: TextButton.styleFrom(
                          foregroundColor: StudioTheme.textSecondary,
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(StudioRadius.control),
                            side: const BorderSide(color: StudioTheme.glassRimSubtle, width: 0.8),
                          ),
                        ),
                        child: Text('Previous', style: StudioText.label),
                      ),
                    ),
                  if (_selectedIndex < _sections.length - 1)
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: StudioTheme.accentCyan,
                        foregroundColor: StudioTheme.textPrimary,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(StudioRadius.control),
                        ),
                      ),
                      onPressed: () => _selectSection(_selectedIndex + 1),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Next: ${_sections[_selectedIndex + 1].navLabel}',
                            style: StudioText.label.copyWith(
                              color: StudioTheme.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 6),
                          const Icon(Icons.arrow_forward_rounded, size: 15),
                        ],
                      ),
                    )
                  else
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: StudioTheme.accentAmber,
                        foregroundColor: StudioTheme.obsidianVoid,
                        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(StudioRadius.control),
                        ),
                      ),
                      icon: const Icon(Icons.check_rounded, size: 16),
                      label: Text(
                        "Got it, Let's Create",
                        style: StudioText.label.copyWith(
                          color: StudioTheme.obsidianVoid,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: () {
                        StudioHaptics.impact();
                        Navigator.pop(context);
                      },
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNavPill(int index, {required bool compact}) {
    final sec = _sections[index];
    final active = _selectedIndex == index;
    return InkWell(
      onTap: () => _selectSection(index),
      borderRadius: BorderRadius.circular(StudioRadius.control),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 12 : 10,
          vertical: compact ? 7 : 10,
        ),
        decoration: BoxDecoration(
          color: active
              ? sec.accentColor.withValues(alpha: 0.14)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(StudioRadius.control),
          border: Border.all(
            color: active
                ? sec.accentColor.withValues(alpha: 0.45)
                : Colors.transparent,
            width: 0.9,
          ),
        ),
        child: Row(
          mainAxisSize: compact ? MainAxisSize.min : MainAxisSize.max,
          children: [
            _buildSectionIcon(
              sec,
              size: 15,
              color: active ? sec.accentColor : StudioTheme.textSecondary,
            ),
            const SizedBox(width: 9),
            if (compact)
              Text(
                sec.navLabel,
                style: StudioText.label.copyWith(
                  fontSize: 12,
                  color: active ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                ),
              )
            else
              Expanded(
                child: Text(
                  sec.navLabel,
                  style: StudioText.label.copyWith(
                    fontSize: 12.5,
                    color: active ? StudioTheme.textPrimary : StudioTheme.textSecondary,
                    fontWeight: active ? FontWeight.w600 : FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionIcon(_GuideSection sec, {required double size, required Color color}) {
    if (sec.studioIcon != null) {
      return StudioIcon(sec.studioIcon!, size: size, color: color);
    }
    return Icon(sec.materialIcon ?? Icons.info_outline_rounded, size: size, color: color);
  }

  Widget _buildDetailPane(_GuideSection section) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      switchInCurve: Curves.easeOut,
      switchOutCurve: Curves.easeIn,
      child: SingleChildScrollView(
        key: ValueKey(section.id),
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Editorial Category Hero Banner
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    section.accentColor.withValues(alpha: 0.14),
                    StudioTheme.glassRecessedFill,
                  ],
                ),
                borderRadius: BorderRadius.circular(StudioRadius.card),
                border: Border.all(
                  color: section.accentColor.withValues(alpha: 0.30),
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: section.accentColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(StudioRadius.control),
                      border: Border.all(
                        color: section.accentColor.withValues(alpha: 0.40),
                        width: 0.8,
                      ),
                    ),
                    child: _buildSectionIcon(
                      section,
                      size: 20,
                      color: section.accentColor,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          section.title,
                          style: StudioText.sectionHeader.copyWith(fontSize: 15),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          section.subtitle,
                          style: StudioText.caption.copyWith(
                            color: StudioTheme.textSecondary,
                            fontSize: 11.5,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Tactile Gesture / Shortcut Cards
            for (final item in section.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 9),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
                  decoration: BoxDecoration(
                    color: StudioTheme.glassElevatedFill,
                    borderRadius: BorderRadius.circular(StudioRadius.card),
                    border: Border.all(
                      color: item.isAccent
                          ? section.accentColor.withValues(alpha: 0.30)
                          : StudioTheme.glassRimSubtle,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Monospace Gesture / Keycap Pill
                      Container(
                        width: 118,
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: item.isAccent
                              ? section.accentColor.withValues(alpha: 0.14)
                              : StudioTheme.obsidianVoid,
                          borderRadius: BorderRadius.circular(StudioRadius.chip),
                          border: Border.all(
                            color: item.isAccent
                                ? section.accentColor.withValues(alpha: 0.42)
                                : StudioTheme.glassRimSubtle,
                            width: 0.8,
                          ),
                        ),
                        child: Text(
                          item.badge,
                          textAlign: TextAlign.center,
                          style: StudioText.monoSmall.copyWith(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: item.isAccent
                                ? section.accentColor
                                : StudioTheme.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.title,
                              style: StudioText.label.copyWith(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item.description,
                              style: StudioText.caption.copyWith(
                                color: StudioTheme.textSecondary,
                                fontSize: 11.5,
                                height: 1.35,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

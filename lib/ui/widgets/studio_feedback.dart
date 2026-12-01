import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../theme/studio_theme.dart';
import 'glass_pod.dart';

/// Semantic tone for [StudioToast] notifications.
enum StudioToastTone { info, success, warning, error }

/// Lightweight, 120Hz-safe haptic feedback helper tailored for tablet stylus & touch UX.
class StudioHaptics {
  const StudioHaptics._();

  /// Crisp micro-tick for tool switching, alignment, keyframe drop, undo/redo, and snaps.
  static void selection() {
    HapticFeedback.selectionClick();
  }

  /// Light tactile confirmation for duplicate, group/ungroup, or zoom reset.
  static void impact() {
    HapticFeedback.lightImpact();
  }

  /// Distinct physical feedback for destructive actions (delete shape / delete keyframe).
  static void destructive() {
    HapticFeedback.mediumImpact();
  }
}

/// Floating smoked-glass top-center studio toast pill.
///
/// Positioned cleanly below the floating top header bar so it never obscures the
/// bottom Timeline dock or left stylus tool rail.
class StudioToast {
  const StudioToast._();

  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  /// Dismisses any currently visible toast immediately.
  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    _activeEntry?.remove();
    _activeEntry = null;
  }

  /// Shows a floating smoked-glass toast pill in the nearest [Overlay].
  static void show(
    BuildContext context,
    String message, {
    StudioToastTone tone = StudioToastTone.info,
    IconData? icon,
    String? actionLabel,
    VoidCallback? onAction,
    Duration duration = const Duration(milliseconds: 2200),
  }) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismiss();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (ctx) => _StudioToastOverlay(
        message: message,
        tone: tone,
        icon: icon,
        actionLabel: actionLabel,
        onAction: onAction != null
            ? () {
                dismiss();
                onAction();
              }
            : null,
        onDismiss: () {
          if (_activeEntry == entry) {
            dismiss();
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
    _dismissTimer = Timer(duration, () {
      if (_activeEntry == entry) {
        dismiss();
      }
    });
  }
}

class _StudioToastOverlay extends StatefulWidget {
  const _StudioToastOverlay({
    required this.message,
    required this.tone,
    this.icon,
    this.actionLabel,
    this.onAction,
    required this.onDismiss,
  });

  final String message;
  final StudioToastTone tone;
  final IconData? icon;
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback onDismiss;

  @override
  State<_StudioToastOverlay> createState() => _StudioToastOverlayState();
}

class _StudioToastOverlayState extends State<_StudioToastOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim;
  late final Animation<double> _opacity;
  late final Animation<Offset> _slide;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 180),
    );
    _opacity = CurvedAnimation(parent: _anim, curve: Curves.easeOut);
    _slide = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _anim, curve: Curves.easeOutCubic));
    _anim.forward();
  }

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  Color get _accentColor => switch (widget.tone) {
        StudioToastTone.info => StudioTheme.accentCyanBright,
        StudioToastTone.success => StudioTheme.successEmerald,
        StudioToastTone.warning => StudioTheme.accentAmberBright,
        StudioToastTone.error => StudioTheme.dangerCrimson,
      };

  IconData get _defaultIcon => switch (widget.tone) {
        StudioToastTone.info => Icons.info_outline_rounded,
        StudioToastTone.success => Icons.check_circle_outline_rounded,
        StudioToastTone.warning => Icons.warning_amber_rounded,
        StudioToastTone.error => Icons.error_outline_rounded,
      };

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: topPadding + 74,
      left: 20,
      right: 20,
      child: IgnorePointer(
        ignoring: widget.onAction == null,
        child: Align(
          alignment: Alignment.topCenter,
          child: SlideTransition(
            position: _slide,
            child: FadeTransition(
              opacity: _opacity,
              child: Material(
                color: Colors.transparent,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: GlassPod(
                    borderRadius: StudioRadius.pill,
                    enableBlur: false,
                    rimColor: _accentColor.withValues(alpha: 0.38),
                    padding: const EdgeInsets.symmetric(
                      horizontal: StudioSpace.md,
                      vertical: StudioSpace.sm,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: _accentColor,
                            shape: BoxShape.circle,
                            boxShadow: [
                              BoxShadow(
                                color: _accentColor.withValues(alpha: 0.55),
                                blurRadius: 6,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          widget.icon ?? _defaultIcon,
                          size: 14,
                          color: _accentColor,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            widget.message,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: StudioText.body.copyWith(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        if (widget.actionLabel != null && widget.onAction != null) ...[
                          const SizedBox(width: 10),
                          InkWell(
                            onTap: widget.onAction,
                            borderRadius: BorderRadius.circular(StudioRadius.chip),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                              decoration: BoxDecoration(
                                color: _accentColor.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(StudioRadius.chip),
                                border: Border.all(
                                  color: _accentColor.withValues(alpha: 0.45),
                                  width: 0.8,
                                ),
                              ),
                              child: Text(
                                widget.actionLabel!,
                                style: StudioText.caption.copyWith(
                                  color: _accentColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

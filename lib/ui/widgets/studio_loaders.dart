import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/studio_theme.dart';
import 'glass_pod.dart';

/// Pure-Flutter diagonal metallic shimmer sweep for Carbon Graphite skeletonizers.
/// Zero external packages, smooth 120Hz animation, and automatic disposal.
class StudioShimmer extends StatefulWidget {
  const StudioShimmer({
    super.key,
    required this.child,
    this.duration = const Duration(milliseconds: 1450),
  });

  final Widget child;
  final Duration duration;

  @override
  State<StudioShimmer> createState() => _StudioShimmerState();
}

class _StudioShimmerState extends State<StudioShimmer> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration)..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      child: widget.child,
      builder: (context, child) {
        final slide = -1.2 + (_controller.value * 2.4);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) {
            return LinearGradient(
              begin: Alignment(slide - 0.5, -0.3),
              end: Alignment(slide + 0.5, 0.3),
              colors: const [
                Color(0x00FFFFFF),
                Color(0x1E818CF8),
                Color(0x14FFFFFF),
                Color(0x00FFFFFF),
              ],
              stops: const [0.0, 0.45, 0.58, 1.0],
            ).createShader(bounds);
          },
          child: child,
        );
      },
    );
  }
}

/// Concentric rounded skeleton placeholder box used inside [StudioShimmer].
class StudioSkeletonBox extends StatelessWidget {
  const StudioSkeletonBox({
    super.key,
    this.width,
    this.height,
    this.borderRadius = StudioRadius.pill,
  });

  final double? width;
  final double? height;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: StudioTheme.obsidianElevated,
        borderRadius: BorderRadius.circular(borderRadius),
      ),
    );
  }
}

/// Bespoke animated pure-vector studio loading spinner:
/// Orbiting Electric Indigo Bezier arc + pulsing Coral-Rose keyframe diamond (`◆`).
class StudioVectorSpinner extends StatefulWidget {
  const StudioVectorSpinner({
    super.key,
    this.size = 38.0,
    this.label,
  });

  final double size;
  final String? label;

  @override
  State<StudioVectorSpinner> createState() => _StudioVectorSpinnerState();
}

class _StudioVectorSpinnerState extends State<StudioVectorSpinner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            return SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(
                painter: _VectorSpinnerPainter(progress: _controller.value),
              ),
            );
          },
        ),
        if (widget.label != null) ...[
          const SizedBox(height: 12),
          Text(
            widget.label!,
            style: StudioText.monoSmall.copyWith(color: StudioTheme.textSecondary),
          ),
        ],
      ],
    );
  }
}

class _VectorSpinnerPainter extends CustomPainter {
  const _VectorSpinnerPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 4.0;

    // Subtle track ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = StudioTheme.glassRimSubtle
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2,
    );

    // Orbiting Electric Indigo arc
    final startAngle = progress * math.pi * 2;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi * 1.15,
      false,
      Paint()
        ..color = StudioTheme.accentCyanBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Pulsing Coral-Rose Keyframe Diamond in center
    final pulse = 0.82 + 0.18 * math.sin(progress * math.pi * 2);
    final r = (size.width * 0.17) * pulse;
    final diamond = Path()
      ..moveTo(center.dx, center.dy - r)
      ..lineTo(center.dx + r, center.dy)
      ..lineTo(center.dx, center.dy + r)
      ..lineTo(center.dx - r, center.dy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = StudioTheme.accentAmber);
  }

  @override
  bool shouldRepaint(covariant _VectorSpinnerPainter old) => old.progress != progress;
}

/// Full Dashboard Skeletonizer mirroring the Studio Templates strip and Recent Files
/// smoked-glass project grid while Drift SQLite and Isolate summaries load.
class StudioProjectGridSkeleton extends StatelessWidget {
  const StudioProjectGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return StudioShimmer(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Editorial Hero Row Skeleton (Continue Working + Quick Start 2x2)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 2, 16, 18),
            child: SizedBox(
              height: 214,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    flex: 6,
                    child: GlassPod(
                      borderRadius: StudioRadius.island,
                      enableBlur: false,
                      padding: const EdgeInsets.all(14),
                      child: const Row(
                        children: [
                          Expanded(
                            flex: 5,
                            child: StudioSkeletonBox(borderRadius: StudioRadius.card),
                          ),
                          SizedBox(width: 18),
                          Expanded(
                            flex: 5,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                StudioSkeletonBox(width: 110, height: 10, borderRadius: 4),
                                SizedBox(height: 10),
                                StudioSkeletonBox(width: 180, height: 18, borderRadius: 5),
                                SizedBox(height: 8),
                                StudioSkeletonBox(width: 140, height: 11, borderRadius: 4),
                                Spacer(),
                                StudioSkeletonBox(width: 136, height: 34, borderRadius: StudioRadius.control),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    flex: 4,
                    child: GlassPod(
                      borderRadius: StudioRadius.island,
                      enableBlur: false,
                      padding: const EdgeInsets.all(12),
                      child: const Column(
                        children: [
                          Row(
                            children: [
                              StudioSkeletonBox(width: 84, height: 10, borderRadius: 4),
                              Spacer(),
                              StudioSkeletonBox(width: 68, height: 10, borderRadius: 4),
                            ],
                          ),
                          SizedBox(height: 10),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: StudioSkeletonBox(borderRadius: StudioRadius.card)),
                                SizedBox(width: 8),
                                Expanded(child: StudioSkeletonBox(borderRadius: StudioRadius.card)),
                              ],
                            ),
                          ),
                          SizedBox(height: 8),
                          Expanded(
                            child: Row(
                              children: [
                                Expanded(child: StudioSkeletonBox(borderRadius: StudioRadius.card)),
                                SizedBox(width: 8),
                                Expanded(child: StudioSkeletonBox(borderRadius: StudioRadius.card)),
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
          ),

          // 2. Recent Files Header Skeleton
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              children: [
                StudioSkeletonBox(width: 96, height: 14, borderRadius: 4),
                SizedBox(width: 8),
                StudioSkeletonBox(width: 26, height: 16, borderRadius: StudioRadius.chip),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // 3. Project Cards Grid Skeleton
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final cols = constraints.maxWidth >= 1380
                    ? 4
                    : (constraints.maxWidth >= 840 ? 3 : 2);
                return GridView.builder(
                  physics: const NeverScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: cols,
                    crossAxisSpacing: 16,
                    mainAxisSpacing: 16,
                    childAspectRatio: 1.28,
                  ),
                  itemCount: cols * 2,
                  itemBuilder: (context, index) {
                    return GlassPod(
                      borderRadius: StudioRadius.island,
                      enableBlur: false,
                      padding: const EdgeInsets.all(10),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: StudioSkeletonBox(borderRadius: StudioRadius.card),
                          ),
                          SizedBox(height: 12),
                          StudioSkeletonBox(width: 120, height: 13, borderRadius: 4),
                          SizedBox(height: 6),
                          StudioSkeletonBox(width: 160, height: 10, borderRadius: 4),
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Code Inspector Skeletonizer used inside [ExportStudioDialog] while compiling
/// Lottie JSON / SVG 1.1 markup in a background Isolate.
class StudioCodeInspectorSkeleton extends StatelessWidget {
  const StudioCodeInspectorSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    const widths = [0.68, 0.86, 0.52, 0.92, 0.74, 0.60, 0.84, 0.45];
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: StudioTheme.obsidianVoid,
        borderRadius: BorderRadius.circular(StudioRadius.control),
        border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: StudioVectorSpinner(size: 32, label: 'COMPILING VECTOR PAYLOAD...'),
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: StudioShimmer(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final w in widths)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: StudioSkeletonBox(
                            width: constraints.maxWidth * w,
                            height: 10,
                            borderRadius: 4,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

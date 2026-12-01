import 'package:flutter/material.dart';
import '../render/canvas_rulers_painter.dart';
import 'home_screen.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';

/// Stage 2 Animated Flutter Studio Splash Screen.
///
/// Seamlessly picks up from the Native Android Vector Launch Drawable (`splash_vector_logo.xml`)
/// with matching Carbon Graphite / Electric Indigo / Coral-Rose geometry, dot-matrix studio void,
/// smoked-glass emblem plinth, and a smooth 3.2-second gradient boot progress bar before
/// entering [HomeScreen].
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _hasNavigated = false;

  static const List<String> _bootStages = [
    'MOUNTING PURE DART VECTOR SCENE GRAPH...',
    'CONNECTING DRIFT SQLITE DRAFT STORE...',
    'WARMING 120HZ BACKGROUND ISOLATE POOL...',
    'PRO STUDIO ENGINE READY',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          _navigateToDashboard();
        }
      })
      ..forward();
  }

  void _navigateToDashboard() {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 450),
        pageBuilder: (context, animation, secondaryAnimation) => const HomeScreen(),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(opacity: animation, child: child);
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int _stageIndexFor(double progress) {
    if (progress < 0.28) return 0;
    if (progress < 0.60) return 1;
    if (progress < 0.90) return 2;
    return 3;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: StudioTheme.obsidianVoid,
      body: Stack(
        fit: StackFit.expand,
        children: [
          // 1. Subtle Infinite Dot-Matrix Studio Void
          const RepaintBoundary(
            child: CustomPaint(
              painter: InfiniteDotVoidPainter(
                viewportOffset: Offset.zero,
                viewportScale: 1.0,
              ),
            ),
          ),

          // 2. Layered Ambient Indigo/Coral Radial Studio Glow
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: Alignment(0.0, -0.15),
                radius: 0.72,
                colors: [
                  Color(0x2B6366F1),
                  Color(0x10F43F5E),
                  Color(0x000B0C0E),
                ],
                stops: [0.0, 0.45, 1.0],
              ),
            ),
          ),

          // 3. Center Emblem Plinth, Wordmark & Smooth Progress Bar Island
          SafeArea(
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, _) {
                final rawProgress = _controller.value;
                final emblemProgress = Curves.easeOutCubic.transform(
                  (rawProgress / 0.65).clamp(0.0, 1.0),
                );
                final barProgress = Curves.easeInOutCubic.transform(rawProgress);
                final pct = (barProgress * 100).round();
                final stageIndex = _stageIndexFor(rawProgress);

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Smoked-Glass Floating Emblem Plinth
                          GlassPod(
                            width: 148,
                            height: 148,
                            borderRadius: 32,
                            enableBlur: false,
                            tintColor: StudioTheme.glassIndigoTint,
                            child: CustomPaint(
                              painter: _SplashEmblemPainter(progress: emblemProgress),
                            ),
                          ),
                          const SizedBox(height: 28),
                          // Studio Wordmark
                          Opacity(
                            opacity: emblemProgress,
                            child: Column(
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      'SVG BUILDER',
                                      style: StudioText.displayTitle.copyWith(
                                        fontSize: 26,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: 1.8,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: StudioTheme.accentAmber,
                                        borderRadius: BorderRadius.circular(StudioRadius.chip),
                                        boxShadow: [
                                          BoxShadow(
                                            color: StudioTheme.accentAmber.withValues(alpha: 0.35),
                                            blurRadius: 12,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: Text(
                                        'PRO STUDIO',
                                        style: StudioText.caption.copyWith(
                                          color: StudioTheme.obsidianVoid,
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 1.1,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  '120HZ TABLET VECTOR ILLUSTRATION & KEYFRAME SUITE',
                                  style: StudioText.monoSmall.copyWith(
                                    color: StudioTheme.textSecondary,
                                    fontSize: 10.5,
                                    letterSpacing: 1.2,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 4. Floating Smoked-Glass Bottom Boot Progress Bar Island
                    Positioned(
                      left: 32,
                      right: 32,
                      bottom: 28,
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 496),
                          child: GlassPod(
                            borderRadius: StudioRadius.island,
                            enableBlur: false,
                            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 8,
                                      height: 8,
                                      decoration: BoxDecoration(
                                        color: StudioTheme.accentAmber,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: StudioTheme.accentAmber.withValues(alpha: 0.6),
                                            blurRadius: 6,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        _bootStages[stageIndex],
                                        style: StudioText.monoSmall.copyWith(
                                          color: StudioTheme.accentCyanBright,
                                          fontSize: 10.5,
                                          fontWeight: FontWeight.w600,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      '$pct%',
                                      style: StudioText.monoSmall.copyWith(
                                        color: StudioTheme.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    InkWell(
                                      onTap: _navigateToDashboard,
                                      borderRadius: BorderRadius.circular(StudioRadius.chip),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                        decoration: BoxDecoration(
                                          color: StudioTheme.glassElevatedFill,
                                          borderRadius: BorderRadius.circular(StudioRadius.chip),
                                          border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                                        ),
                                        child: Text(
                                          'SKIP →',
                                          style: StudioText.monoSmall.copyWith(
                                            color: StudioTheme.textPrimary,
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                // Custom Glowing Gradient Progress Bar
                                LayoutBuilder(
                                  builder: (context, constraints) {
                                    final fillWidth = (constraints.maxWidth * barProgress).clamp(0.0, constraints.maxWidth);
                                    return Container(
                                      height: 6,
                                      decoration: BoxDecoration(
                                        color: StudioTheme.glassRecessedFill,
                                        borderRadius: BorderRadius.circular(3),
                                      ),
                                      alignment: Alignment.centerLeft,
                                      child: Container(
                                        width: fillWidth,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(3),
                                          gradient: const LinearGradient(
                                            colors: [
                                              StudioTheme.accentCyan,
                                              StudioTheme.accentCyanBright,
                                              StudioTheme.accentAmberBright,
                                            ],
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: StudioTheme.accentCyanBright.withValues(alpha: 0.45),
                                              blurRadius: 8,
                                            ),
                                          ],
                                        ),
                                      ),
                                    );
                                  },
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _SplashEmblemPainter extends CustomPainter {
  const _SplashEmblemPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 144.0;
    final sy = size.height / 144.0;
    canvas.save();
    canvas.scale(sx, sy);

    // Electric Indigo Bezier Orbit Ring
    final bezierPath = Path()
      ..moveTo(32, 100)
      ..cubicTo(32, 46, 112, 46, 112, 100);
    canvas.drawPath(
      bezierPath,
      Paint()
        ..color = StudioTheme.accentCyan.withValues(alpha: 0.28)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawPath(
      bezierPath,
      Paint()
        ..color = StudioTheme.accentCyanBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round,
    );

    // Bezier Handle Tangent Line & Control Nodes
    final span = 38.0 * progress;
    canvas.drawLine(
      Offset(72 - span, 56),
      Offset(72 + span, 56),
      Paint()
        ..color = StudioTheme.accentCyanBright.withValues(alpha: 0.85)
        ..strokeWidth = 2.0,
    );
    canvas.drawCircle(
      Offset(72 - span, 56),
      5.2,
      Paint()..color = StudioTheme.textPrimary,
    );
    canvas.drawCircle(
      Offset(72 - span, 56),
      5.2,
      Paint()
        ..color = StudioTheme.accentCyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
    canvas.drawCircle(
      Offset(72 + span, 56),
      5.2,
      Paint()..color = StudioTheme.textPrimary,
    );
    canvas.drawCircle(
      Offset(72 + span, 56),
      5.2,
      Paint()
        ..color = StudioTheme.accentCyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Coral-Rose Center Keyframe Diamond & Pen Nib
    final nibPath = Path()
      ..moveTo(72, 32)
      ..lineTo(94, 64)
      ..lineTo(72, 112)
      ..lineTo(50, 64)
      ..close();
    canvas.drawPath(nibPath, Paint()..color = StudioTheme.accentAmber);
    canvas.drawPath(
      nibPath,
      Paint()
        ..color = StudioTheme.accentAmberBright
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );

    // Inner Nib Eyelet & Slit
    canvas.drawCircle(const Offset(72, 58), 5.0, Paint()..color = StudioTheme.obsidianVoid);
    canvas.drawLine(
      const Offset(72, 32),
      const Offset(72, 54),
      Paint()
        ..color = StudioTheme.obsidianVoid
        ..strokeWidth = 2.5,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SplashEmblemPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

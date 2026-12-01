import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../render/canvas_rulers_painter.dart';
import '../services/compute_isolate_service.dart';
import '../services/database/database.dart';
import '../services/studio_tour_service.dart';
import 'home_screen.dart';
import 'theme/studio_theme.dart';
import 'widgets/glass_pod.dart';

/// Stage 2 Animated Flutter Studio Splash Screen.
///
/// Seamlessly picks up from the Native Android Vector Launch Drawable (`splash_vector_logo.xml`)
/// with matching Carbon Graphite / Electric Indigo / Coral-Rose geometry, dot-matrix studio void,
/// smoked-glass emblem plinth, real background project/thumbnail pre-warming, and a smooth
/// 3.2-second gradient boot progress bar before morphing into [HomeScreen].
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _hasNavigated = false;

  // Real studio pre-warming state (eliminates post-splash skeleton flash)
  AppDatabase? _prewarmedDb;
  bool _handedOffDatabase = false;
  List<Project>? _preloadedProjects;
  Map<String, DocumentMetadataSummary>? _preloadedSummaries;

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

    _prewarmStudio();
  }

  Future<void> _prewarmStudio() async {
    try {
      await StudioTourService.instance.init();
      final db = AppDatabase();
      _prewarmedDb = db;
      final list = await db.getAllProjects();
      if (!mounted || _hasNavigated) return;
      final rawMap = <String, String>{
        for (final p in list) p.id: p.jsonContent,
      };
      final summaries = await ComputeIsolateService.decodeProjectSummariesAsync(rawMap);
      if (!mounted || _hasNavigated) return;
      _preloadedProjects = list;
      _preloadedSummaries = summaries;
    } catch (_) {
      // Gracefully fall back to HomeScreen's own loader (e.g. in headless widget tests).
    }
  }

  void _navigateToDashboard() {
    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    final db = _prewarmedDb;
    if (db != null) {
      _handedOffDatabase = true;
    }

    Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 480),
        pageBuilder: (context, animation, secondaryAnimation) => HomeScreen(
          database: db,
          ownsDatabase: db != null,
          preloadedProjects: _preloadedProjects,
          preloadedSummaries: _preloadedSummaries,
        ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          final curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
              child: child,
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    if (!_handedOffDatabase) {
      _prewarmedDb?.close();
    }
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

          // 3. Center Emblem Plinth, Ambient Orbit, Wordmark & Smooth Progress Bar Island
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
                    // Subtle Top-Left Engine Telemetry Chip
                    Positioned(
                      top: 16,
                      left: 20,
                      child: Opacity(
                        opacity: emblemProgress * 0.85,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: StudioTheme.glassRecessedFill,
                            borderRadius: BorderRadius.circular(StudioRadius.pill),
                            border: Border.all(color: StudioTheme.glassRimSubtle, width: 0.8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: const BoxDecoration(
                                  color: StudioTheme.successEmerald,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 7),
                              Text(
                                'SVG BUILDER PRO · v2.0 · 120HZ IMPELLER',
                                style: StudioText.monoSmall.copyWith(
                                  color: StudioTheme.textSecondary,
                                  fontSize: 9.5,
                                  letterSpacing: 0.8,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // Ambient Bezier Orbit + Hero Smoked-Glass Floating Emblem Plinth
                          SizedBox(
                            width: 216,
                            height: 216,
                            child: Stack(
                              alignment: Alignment.center,
                              children: [
                                CustomPaint(
                                  size: const Size(216, 216),
                                  painter: _SplashOrbitPainter(progress: rawProgress),
                                ),
                                Hero(
                                  tag: 'studio_brand_mark',
                                  child: GlassPod(
                                    width: 148,
                                    height: 148,
                                    borderRadius: 32,
                                    enableBlur: false,
                                    tintColor: StudioTheme.glassIndigoTint,
                                    child: CustomPaint(
                                      painter: _SplashEmblemPainter(progress: emblemProgress),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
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
                                    final fillWidth = (constraints.maxWidth * barProgress)
                                        .clamp(0.0, constraints.maxWidth);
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

/// Subtle ambient vector orbit ring + orbiting Bezier node markers around the splash plinth.
class _SplashOrbitPainter extends CustomPainter {
  const _SplashOrbitPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.47;

    // Subtle concentric guide ring
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = StudioTheme.accentCyan.withValues(alpha: 0.14)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0,
    );

    // Sweeping Electric Indigo arc
    final startAngle = -math.pi / 2 + (progress * math.pi * 1.4);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi * 0.42,
      false,
      Paint()
        ..color = StudioTheme.accentCyanBright.withValues(alpha: 0.55)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6
        ..strokeCap = StrokeCap.round,
    );

    // Orbiting vector anchor dot & opposing coral keyframe diamond
    final p1 = Offset(
      center.dx + radius * math.cos(startAngle + math.pi * 0.42),
      center.dy + radius * math.sin(startAngle + math.pi * 0.42),
    );
    canvas.drawCircle(p1, 3.6, Paint()..color = StudioTheme.textPrimary);
    canvas.drawCircle(
      p1,
      3.6,
      Paint()
        ..color = StudioTheme.accentCyan
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );

    final oppAngle = startAngle + math.pi;
    final p2 = Offset(
      center.dx + radius * math.cos(oppAngle),
      center.dy + radius * math.sin(oppAngle),
    );
    final diamond = Path()
      ..moveTo(p2.dx, p2.dy - 4.2)
      ..lineTo(p2.dx + 4.2, p2.dy)
      ..lineTo(p2.dx, p2.dy + 4.2)
      ..lineTo(p2.dx - 4.2, p2.dy)
      ..close();
    canvas.drawPath(diamond, Paint()..color = StudioTheme.accentAmberBright);
  }

  @override
  bool shouldRepaint(covariant _SplashOrbitPainter oldDelegate) =>
      oldDelegate.progress != progress;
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

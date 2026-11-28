import 'dart:math' as math;
import '../core.dart';

/// Descriptor for a pre-built animated studio project or tutorial template.
class SampleProjectTemplate {
  const SampleProjectTemplate({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.builder,
  });

  final String id;
  final String title;
  final String subtitle;
  final String tag;
  final Document Function() builder;
}

/// Pure Dart generator of rich, multi-layered, keyframe-animated [Document] scenes
/// for the Native Vector Intro Engine, Sample Animations Showcase, and Guided Animation Lab.
///
/// NOTE: Every hollow / wireframe shape explicitly sets `fill: null` on [ShapeStyle]
/// so stroke-only rings never fall back to solid black (`0xFF000000`).
class SampleProjectsCatalog {
  SampleProjectsCatalog._();

  static final List<SampleProjectTemplate> templates = [
    SampleProjectTemplate(
      id: 'sample_bouncing_badge',
      title: 'Bouncing Emblem',
      subtitle: 'Squash-and-stretch scale, vertical bounce & color morphing',
      tag: 'Squash & Stretch',
      builder: buildBouncingBadgeSample,
    ),
    SampleProjectTemplate(
      id: 'sample_solar_orbit',
      title: 'Orbital Vector Rig',
      subtitle: 'Multi-layer center-pivoted orbital rotation & pulsing rings',
      tag: 'Orbital Rig',
      builder: buildSolarOrbitSample,
    ),
    SampleProjectTemplate(
      id: 'sample_cyber_pulse',
      title: 'Kinetic Studio Pulse',
      subtitle: 'Synchronized multi-ring expansion, rotation & opacity wave',
      tag: 'Kinetic Motion',
      builder: buildKineticPulseSample,
    ),
    SampleProjectTemplate(
      id: 'sample_stress_benchmark',
      title: '120Hz Stress Benchmark (250 Nodes)',
      subtitle: '250 simultaneous animated vector shapes, stars & Bezier paths',
      tag: '250-NODE STRESS TEST',
      builder: buildStressTestDocument,
    ),
    SampleProjectTemplate(
      id: 'sample_complex_elements_benchmark',
      title: 'Complex Vector Rig (12,000+ Bezier Segs)',
      subtitle: 'Deep nested groups, 80-segment cubic splines, evenOdd gears & color tracks',
      tag: 'COMPLEX RIG BENCHMARK',
      builder: buildComplexElementsStressDocument,
    ),
  ];

  /// Self-animating 120Hz 3D Isometric Vector Cube + Cubic Bezier Control Cage
  /// rendered live by [IntroEngineScreen].
  static Document buildIntroLogoDocument() {
    const double w = 960;
    const double h = 540;
    const double cx = w / 2;
    const double cy = h / 2;

    // 1. Hollow Outer & Inner Orbital Rings (`fill: null`!)
    const outerRing = EllipseNode(
      id: 'intro_outer_ring',
      name: 'Outer Telemetry Ring',
      cx: cx,
      cy: cy,
      rx: 210,
      ry: 210,
      style: ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF1E293B),
        strokeWidth: 1.5,
      ),
    );

    const tiltedOrbitA = EllipseNode(
      id: 'intro_tilted_orbit_a',
      name: 'Primary Orbital Ellipse',
      cx: cx,
      cy: cy,
      rx: 195,
      ry: 86,
      transform: Transform2D(originX: cx, originY: cy, rotation: -22),
      style: ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF06B6D4),
        strokeWidth: 2.5,
      ),
    );

    const tiltedOrbitB = EllipseNode(
      id: 'intro_tilted_orbit_b',
      name: 'Secondary Amber Orbit',
      cx: cx,
      cy: cy,
      rx: 175,
      ry: 72,
      transform: Transform2D(originX: cx, originY: cy, rotation: 38),
      style: ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF78350F),
        strokeWidth: 1.75,
      ),
    );

    const cyanOrbit = EllipseNode(
      id: 'intro_cyan_orbit',
      name: 'Cyan Bezier Ring',
      cx: cx,
      cy: cy,
      rx: 148,
      ry: 148,
      transform: Transform2D(originX: cx, originY: cy),
      style: ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF22D3EE),
        strokeWidth: 3.0,
      ),
    );

    // 2. 3D Isometric Vector Cube Faces (Top Amber Face, Left Cyan-Slate Face, Right Obsidian Face)
    // Isometric vertices centered around (cx, cy):
    // Center vertex: (cx, cy)
    // Top apex: (cx, cy - 104)
    // Top-Right: (cx + 90, cy - 52)
    // Bottom-Right: (cx + 90, cy + 52)
    // Bottom apex: (cx, cy + 104)
    // Bottom-Left: (cx - 90, cy + 52)
    // Top-Left: (cx - 90, cy - 52)
    final cubeTopFace = PathNode(
      id: 'intro_amber_nib',
      name: 'Cube Top Amber Face',
      transform: const Transform2D(originX: cx, originY: cy),
      path: PathData.polyline(
        const [
          Vec2(cx, cy - 104),
          Vec2(cx + 90, cy - 52),
          Vec2(cx, cy),
          Vec2(cx - 90, cy - 52),
        ],
        closed: true,
      ),
      style: const ShapeStyle(
        fill: RgbaColor(0xFF291F0E),
        stroke: RgbaColor(0xFFF59E0B),
        strokeWidth: 3.0,
        strokeJoin: StrokeJoin.round,
      ),
    );

    final cubeLeftFace = PathNode(
      id: 'intro_cube_left',
      name: 'Cube Left Cyan Face',
      transform: const Transform2D(originX: cx, originY: cy),
      path: PathData.polyline(
        const [
          Vec2(cx - 90, cy - 52),
          Vec2(cx, cy),
          Vec2(cx, cy + 104),
          Vec2(cx - 90, cy + 52),
        ],
        closed: true,
      ),
      style: const ShapeStyle(
        fill: RgbaColor(0xFF11262E),
        stroke: RgbaColor(0xFF22D3EE),
        strokeWidth: 2.5,
        strokeJoin: StrokeJoin.round,
      ),
    );

    final cubeRightFace = PathNode(
      id: 'intro_cube_right',
      name: 'Cube Right Obsidian Face',
      transform: const Transform2D(originX: cx, originY: cy),
      path: PathData.polyline(
        const [
          Vec2(cx, cy),
          Vec2(cx + 90, cy - 52),
          Vec2(cx + 90, cy + 52),
          Vec2(cx, cy + 104),
        ],
        closed: true,
      ),
      style: const ShapeStyle(
        fill: RgbaColor(0xFF13171D),
        stroke: RgbaColor(0xFF06B6D4),
        strokeWidth: 2.5,
        strokeJoin: StrokeJoin.round,
      ),
    );

    // Center Vertex Node & Corner Anchor Nodes on the Isometric Cube
    const centerVertexDot = EllipseNode(
      id: 'intro_nib_eyelet',
      name: 'Center Isometric Vertex',
      cx: cx,
      cy: cy,
      rx: 6,
      ry: 6,
      style: ShapeStyle(
        fill: RgbaColor(0xFFFFFFFF),
        stroke: RgbaColor(0xFFF59E0B),
        strokeWidth: 2.5,
      ),
    );

    // 3. Bezier Tangent Handle Bar & Control Nodes
    const tangentBar = RectNode(
      id: 'intro_tangent_bar',
      name: 'Bezier Tangent Bar',
      x: cx - 140,
      y: cy - 105.5,
      width: 280,
      height: 2,
      style: ShapeStyle(fill: RgbaColor(0xFF22D3EE)),
    );

    const leftHandle = EllipseNode(
      id: 'intro_handle_left',
      name: 'Left Control Point',
      cx: cx - 140,
      cy: cy - 104,
      rx: 7,
      ry: 7,
      style: ShapeStyle(
        fill: RgbaColor(0xFF0D1014),
        stroke: RgbaColor(0xFF22D3EE),
        strokeWidth: 2.5,
      ),
    );

    const rightHandle = EllipseNode(
      id: 'intro_handle_right',
      name: 'Right Control Point',
      cx: cx + 140,
      cy: cy - 104,
      rx: 7,
      ry: 7,
      style: ShapeStyle(
        fill: RgbaColor(0xFF0D1014),
        stroke: RgbaColor(0xFFF59E0B),
        strokeWidth: 2.5,
      ),
    );

    // 4. Orbiting Satellite Keyframe Diamonds
    const satLeft = RectNode(
      id: 'intro_sat_left',
      name: 'Left Keyframe Node',
      x: cx - 208,
      y: cy - 10,
      width: 20,
      height: 20,
      cornerRadius: 3,
      transform: Transform2D(originX: cx - 198, originY: cy, rotation: 45),
      style: ShapeStyle(
        fill: RgbaColor(0xFF06B6D4),
        stroke: RgbaColor(0xFFFFFFFF),
        strokeWidth: 1.5,
      ),
    );

    const satRight = RectNode(
      id: 'intro_sat_right',
      name: 'Right Keyframe Node',
      x: cx + 188,
      y: cy - 10,
      width: 20,
      height: 20,
      cornerRadius: 3,
      transform: Transform2D(originX: cx + 198, originY: cy, rotation: 45),
      style: ShapeStyle(
        fill: RgbaColor(0xFFF59E0B),
        stroke: RgbaColor(0xFFFFFFFF),
        strokeWidth: 1.5,
      ),
    );

    final root = GroupNode(
      id: Document.rootId,
      name: 'Root',
      children: [
        const GroupNode(
          id: 'layer_telemetry',
          name: 'Orbital Telemetry Rings',
          children: [outerRing, tiltedOrbitB, tiltedOrbitA, cyanOrbit],
        ),
        GroupNode(
          id: 'layer_emblem',
          name: 'Isometric Vector Cube',
          children: [cubeLeftFace, cubeRightFace, cubeTopFace, centerVertexDot],
        ),
        const GroupNode(
          id: 'layer_handles',
          name: 'Bezier Control Cage',
          children: [tangentBar, leftHandle, rightHandle, satLeft, satRight],
        ),
      ],
    );

    final cubeFloatY = Track(
      AnimProperty.y,
      const [
        Keyframe(0.0, 18.0, easing: Easing.easeInOut),
        Keyframe(1.5, -18.0, easing: Easing.easeInOut),
        Keyframe(3.0, 18.0, easing: Easing.easeInOut),
      ],
    );

    final cubeRot = Track(
      AnimProperty.rotation,
      const [
        Keyframe(0.0, -8.0, easing: Easing.easeInOut),
        Keyframe(1.5, 8.0, easing: Easing.easeInOut),
        Keyframe(3.0, -8.0, easing: Easing.easeInOut),
      ],
    );

    final animations = <String, NodeAnimation>{
      'intro_cyan_orbit': NodeAnimation({
        AnimProperty.scaleX: Track(
          AnimProperty.scaleX,
          const [
            Keyframe(0.0, 0.92, easing: Easing.easeInOut),
            Keyframe(1.5, 1.06, easing: Easing.easeInOut),
            Keyframe(3.0, 0.92, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.scaleY: Track(
          AnimProperty.scaleY,
          const [
            Keyframe(0.0, 0.92, easing: Easing.easeInOut),
            Keyframe(1.5, 1.06, easing: Easing.easeInOut),
            Keyframe(3.0, 0.92, easing: Easing.easeInOut),
          ],
        ),
      }),
      'intro_tilted_orbit_a': NodeAnimation({
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          const [
            Keyframe(0.0, -22.0, easing: Easing.easeInOut),
            Keyframe(1.5, -8.0, easing: Easing.easeInOut),
            Keyframe(3.0, -22.0, easing: Easing.easeInOut),
          ],
        ),
      }),
      'intro_tilted_orbit_b': NodeAnimation({
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          const [
            Keyframe(0.0, 38.0, easing: Easing.easeInOut),
            Keyframe(1.5, 22.0, easing: Easing.easeInOut),
            Keyframe(3.0, 38.0, easing: Easing.easeInOut),
          ],
        ),
      }),
      'intro_amber_nib': NodeAnimation({
        AnimProperty.y: cubeFloatY,
        AnimProperty.rotation: cubeRot,
      }),
      'intro_cube_left': NodeAnimation({
        AnimProperty.y: cubeFloatY,
        AnimProperty.rotation: cubeRot,
      }),
      'intro_cube_right': NodeAnimation({
        AnimProperty.y: cubeFloatY,
        AnimProperty.rotation: cubeRot,
      }),
      'intro_nib_eyelet': NodeAnimation({
        AnimProperty.y: cubeFloatY,
      }),
      'intro_tangent_bar': NodeAnimation({
        AnimProperty.y: cubeFloatY,
      }),
      'intro_handle_left': NodeAnimation({
        AnimProperty.x: Track(
          AnimProperty.x,
          const [
            Keyframe(0.0, 24.0, easing: Easing.easeInOut),
            Keyframe(1.5, -18.0, easing: Easing.easeInOut),
            Keyframe(3.0, 24.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.y: cubeFloatY,
      }),
      'intro_handle_right': NodeAnimation({
        AnimProperty.x: Track(
          AnimProperty.x,
          const [
            Keyframe(0.0, -24.0, easing: Easing.easeInOut),
            Keyframe(1.5, 18.0, easing: Easing.easeInOut),
            Keyframe(3.0, -24.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.y: cubeFloatY,
      }),
      'intro_sat_left': NodeAnimation({
        AnimProperty.y: Track(
          AnimProperty.y,
          const [
            Keyframe(0.0, -45.0, easing: Easing.easeInOut),
            Keyframe(1.5, 45.0, easing: Easing.easeInOut),
            Keyframe(3.0, -45.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          const [
            Keyframe(0.0, 45.0, easing: Easing.linear),
            Keyframe(3.0, 225.0, easing: Easing.linear),
          ],
        ),
      }),
      'intro_sat_right': NodeAnimation({
        AnimProperty.y: Track(
          AnimProperty.y,
          const [
            Keyframe(0.0, 45.0, easing: Easing.easeInOut),
            Keyframe(1.5, -45.0, easing: Easing.easeInOut),
            Keyframe(3.0, 45.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          const [
            Keyframe(0.0, 45.0, easing: Easing.linear),
            Keyframe(3.0, -135.0, easing: Easing.linear),
          ],
        ),
      }),
    };

    return Document(
      width: w,
      height: h,
      background: const RgbaColor(0xFF0D1014),
      root: root,
      animations: animations,
      duration: 3.0,
      fps: 60.0,
    );
  }

  /// Starter document for the 6-Step Guided "Make an Animation" Lab.
  ///
  /// Uses `fill: null` on all hollow rings and motion trajectory guides so the
  /// target reticle renders as a crisp hollow cyan target instead of a black circle.
  static Document buildGuidedTutorialStarterDocument() {
    const double w = 1024;
    const double h = 768;

    const stageGrid = RectNode(
      id: 'stage_floor',
      name: 'Stage Horizon',
      x: 112,
      y: 590,
      width: 800,
      height: 4,
      cornerRadius: 2,
      locked: true,
      style: ShapeStyle(fill: RgbaColor(0xFF232B36)),
    );

    // Curved motion trajectory guide connecting start (245, 495) to target (760, 280)
    final trajectoryArc = PathNode(
      id: 'motion_guide_arc',
      name: 'Motion Trajectory Arc',
      locked: true,
      path: const PathData([
        MoveTo(Vec2(245, 495)),
        CubicTo(Vec2(410, 260), Vec2(580, 240), Vec2(760, 280)),
      ]),
      style: const ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF1E293B),
        strokeWidth: 2.5,
        strokeCap: StrokeCap.round,
      ),
    );

    // Outer & Inner Hollow Cyan Target Reticle (`fill: null`!)
    const targetRing = EllipseNode(
      id: 'target_goal_ring',
      name: 'Target Destination Ring',
      cx: 760,
      cy: 280,
      rx: 78,
      ry: 78,
      locked: true,
      style: ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF06B6D4),
        strokeWidth: 2.5,
      ),
    );

    const targetInnerRing = EllipseNode(
      id: 'target_goal_bullseye',
      name: 'Target Bullseye Ring',
      cx: 760,
      cy: 280,
      rx: 28,
      ry: 28,
      locked: true,
      style: ShapeStyle(
        fill: RgbaColor(0xFF11262E),
        stroke: RgbaColor(0xFF22D3EE),
        strokeWidth: 1.5,
      ),
    );

    const heroBadge = RectNode(
      id: 'hero_star_box',
      name: 'Hero Glider Cube',
      x: 180,
      y: 430,
      width: 130,
      height: 130,
      cornerRadius: 26,
      transform: Transform2D(originX: 245, originY: 495),
      style: ShapeStyle(
        fill: RgbaColor(0xFFF59E0B),
        stroke: RgbaColor(0xFFFBBF24),
        strokeWidth: 3,
      ),
    );

    return Document(
      width: w,
      height: h,
      background: const RgbaColor(0xFF13171D),
      duration: 3.0,
      fps: 60.0,
      root: GroupNode(
        id: Document.rootId,
        name: 'Root',
        children: [
          GroupNode(
            id: 'layer_guide_bg',
            name: 'Stage Guides (Locked)',
            locked: true,
            children: [stageGrid, trajectoryArc, targetRing, targetInnerRing],
          ),
          const GroupNode(
            id: 'layer_hero',
            name: 'Hero Animation Layer',
            children: [heroBadge],
          ),
        ],
      ),
    );
  }

  /// Pre-built Sample 1: Bouncing Emblem with Squash & Stretch.
  static Document buildBouncingBadgeSample() {
    const double w = 1024;
    const double h = 768;

    const shadow = EllipseNode(
      id: 'bounce_shadow',
      name: 'Floor Shadow',
      cx: 512,
      cy: 610,
      rx: 95,
      ry: 18,
      transform: Transform2D(originX: 512, originY: 610),
      style: ShapeStyle(fill: RgbaColor(0xFF090B0E)),
    );

    const orb = RectNode(
      id: 'bounce_hero',
      name: 'Bouncing Studio Cube',
      x: 432,
      y: 160,
      width: 160,
      height: 160,
      cornerRadius: 36,
      transform: Transform2D(originX: 512, originY: 240),
      style: ShapeStyle(
        fill: RgbaColor(0xFFF59E0B),
        stroke: RgbaColor(0xFFFBBF24),
        strokeWidth: 4,
      ),
    );

    return Document(
      width: w,
      height: h,
      background: const RgbaColor(0xFF13171D),
      duration: 2.0,
      fps: 60.0,
      root: const GroupNode(
        id: Document.rootId,
        name: 'Root',
        children: [
          GroupNode(
            id: 'layer_1',
            name: 'Bounce Stage',
            children: [shadow, orb],
          ),
        ],
      ),
      animations: {
        'bounce_hero': NodeAnimation({
          AnimProperty.y: Track(
            AnimProperty.y,
            const [
              Keyframe(0.0, 0.0, easing: Easing.easeIn),
              Keyframe(1.0, 280.0, easing: Easing.easeOut),
              Keyframe(2.0, 0.0, easing: Easing.easeInOut),
            ],
          ),
          AnimProperty.scaleX: Track(
            AnimProperty.scaleX,
            const [
              Keyframe(0.0, 1.0, easing: Easing.easeIn),
              Keyframe(0.9, 0.88, easing: Easing.easeOut),
              Keyframe(1.0, 1.28, easing: Easing.easeOut),
              Keyframe(1.2, 0.92, easing: Easing.easeInOut),
              Keyframe(2.0, 1.0),
            ],
          ),
          AnimProperty.scaleY: Track(
            AnimProperty.scaleY,
            const [
              Keyframe(0.0, 1.0, easing: Easing.easeIn),
              Keyframe(0.9, 1.15, easing: Easing.easeOut),
              Keyframe(1.0, 0.74, easing: Easing.easeOut),
              Keyframe(1.2, 1.08, easing: Easing.easeInOut),
              Keyframe(2.0, 1.0),
            ],
          ),
          AnimProperty.rotation: Track(
            AnimProperty.rotation,
            const [
              Keyframe(0.0, 0.0, easing: Easing.easeInOut),
              Keyframe(1.0, 90.0, easing: Easing.easeInOut),
              Keyframe(2.0, 180.0, easing: Easing.easeInOut),
            ],
          ),
          AnimProperty.fill: Track(
            AnimProperty.fill,
            [
              Keyframe(0.0, const RgbaColor(0xFFF59E0B).value.toDouble()),
              Keyframe(1.0, const RgbaColor(0xFF06B6D4).value.toDouble()),
              Keyframe(2.0, const RgbaColor(0xFFF59E0B).value.toDouble()),
            ],
          ),
        }),
        'bounce_shadow': NodeAnimation({
          AnimProperty.scaleX: Track(
            AnimProperty.scaleX,
            const [
              Keyframe(0.0, 0.55, easing: Easing.easeIn),
              Keyframe(1.0, 1.35, easing: Easing.easeOut),
              Keyframe(2.0, 0.55, easing: Easing.easeInOut),
            ],
          ),
          AnimProperty.opacity: Track(
            AnimProperty.opacity,
            const [
              Keyframe(0.0, 0.35, easing: Easing.easeIn),
              Keyframe(1.0, 0.85, easing: Easing.easeOut),
              Keyframe(2.0, 0.35, easing: Easing.easeInOut),
            ],
          ),
        }),
      },
    );
  }

  /// Pre-built Sample 2: Orbital Vector System (`fill: null` on orbital track!).
  static Document buildSolarOrbitSample() {
    const double w = 1024;
    const double h = 768;
    const double cx = 512;
    const double cy = 384;

    const orbitTrack = EllipseNode(
      id: 'orbit_path_ring',
      name: 'Orbital Track',
      cx: cx,
      cy: cy,
      rx: 220,
      ry: 220,
      style: ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF232B36),
        strokeWidth: 2,
      ),
    );

    const sunCore = EllipseNode(
      id: 'sun_core',
      name: 'Amber Core Sun',
      cx: cx,
      cy: cy,
      rx: 68,
      ry: 68,
      transform: Transform2D(originX: cx, originY: cy),
      style: ShapeStyle(
        fill: RgbaColor(0xFFF59E0B),
        stroke: RgbaColor(0xFFFBBF24),
        strokeWidth: 5,
      ),
    );

    const planet = EllipseNode(
      id: 'cyan_planet',
      name: 'Orbiting Cyan Planet',
      cx: cx + 220,
      cy: cy,
      rx: 28,
      ry: 28,
      // Pivot around the Sun's center (cx, cy)!
      transform: Transform2D(originX: cx, originY: cy),
      style: ShapeStyle(
        fill: RgbaColor(0xFF06B6D4),
        stroke: RgbaColor(0xFF22D3EE),
        strokeWidth: 3.5,
      ),
    );

    return Document(
      width: w,
      height: h,
      background: const RgbaColor(0xFF13171D),
      duration: 3.0,
      fps: 60.0,
      root: const GroupNode(
        id: Document.rootId,
        name: 'Root',
        children: [
          GroupNode(
            id: 'layer_solar',
            name: 'Orbital System',
            children: [orbitTrack, sunCore, planet],
          ),
        ],
      ),
      animations: {
        'cyan_planet': NodeAnimation({
          AnimProperty.rotation: Track(
            AnimProperty.rotation,
            const [
              Keyframe(0.0, 0.0, easing: Easing.linear),
              Keyframe(3.0, 360.0, easing: Easing.linear),
            ],
          ),
        }),
        'sun_core': NodeAnimation({
          AnimProperty.scaleX: Track(
            AnimProperty.scaleX,
            const [
              Keyframe(0.0, 1.0, easing: Easing.easeInOut),
              Keyframe(1.5, 1.18, easing: Easing.easeInOut),
              Keyframe(3.0, 1.0, easing: Easing.easeInOut),
            ],
          ),
          AnimProperty.scaleY: Track(
            AnimProperty.scaleY,
            const [
              Keyframe(0.0, 1.0, easing: Easing.easeInOut),
              Keyframe(1.5, 1.18, easing: Easing.easeInOut),
              Keyframe(3.0, 1.0, easing: Easing.easeInOut),
            ],
          ),
        }),
      },
    );
  }

  /// Pre-built Sample 3: Kinetic Studio Pulse (`fill: null` on outer frame!).
  static Document buildKineticPulseSample() {
    const double w = 1024;
    const double h = 768;
    const double cx = 512;
    const double cy = 384;

    const ringOuter = RectNode(
      id: 'pulse_outer',
      name: 'Outer Cyan Frame',
      x: cx - 180,
      y: cy - 180,
      width: 360,
      height: 360,
      cornerRadius: 48,
      transform: Transform2D(originX: cx, originY: cy),
      style: ShapeStyle(
        fill: null,
        stroke: RgbaColor(0xFF06B6D4),
        strokeWidth: 5,
      ),
    );

    const ringInner = RectNode(
      id: 'pulse_inner',
      name: 'Inner Amber Diamond',
      x: cx - 100,
      y: cy - 100,
      width: 200,
      height: 200,
      cornerRadius: 28,
      transform: Transform2D(originX: cx, originY: cy, rotation: 45),
      style: ShapeStyle(
        fill: RgbaColor(0xFFF59E0B),
        stroke: RgbaColor(0xFFFBBF24),
        strokeWidth: 4,
      ),
    );

    return Document(
      width: w,
      height: h,
      background: const RgbaColor(0xFF13171D),
      duration: 2.5,
      fps: 60.0,
      root: const GroupNode(
        id: Document.rootId,
        name: 'Root',
        children: [
          GroupNode(
            id: 'layer_kinetic',
            name: 'Kinetic Rings',
            children: [ringOuter, ringInner],
          ),
        ],
      ),
      animations: {
        'pulse_outer': NodeAnimation({
          AnimProperty.rotation: Track(
            AnimProperty.rotation,
            const [
              Keyframe(0.0, 0.0, easing: Easing.easeInOut),
              Keyframe(1.25, 90.0, easing: Easing.easeInOut),
              Keyframe(2.5, 180.0, easing: Easing.easeInOut),
            ],
          ),
          AnimProperty.scaleX: Track(
            AnimProperty.scaleX,
            const [
              Keyframe(0.0, 0.85, easing: Easing.easeInOut),
              Keyframe(1.25, 1.15, easing: Easing.easeInOut),
              Keyframe(2.5, 0.85, easing: Easing.easeInOut),
            ],
          ),
          AnimProperty.scaleY: Track(
            AnimProperty.scaleY,
            const [
              Keyframe(0.0, 0.85, easing: Easing.easeInOut),
              Keyframe(1.25, 1.15, easing: Easing.easeInOut),
              Keyframe(2.5, 0.85, easing: Easing.easeInOut),
            ],
          ),
        }),
        'pulse_inner': NodeAnimation({
          AnimProperty.rotation: Track(
            AnimProperty.rotation,
            const [
              Keyframe(0.0, 45.0, easing: Easing.easeInOut),
              Keyframe(1.25, -45.0, easing: Easing.easeInOut),
              Keyframe(2.5, 45.0, easing: Easing.easeInOut),
            ],
          ),
        }),
      },
    );
  }

  /// Heavy 120Hz Stress Benchmark Scene: Generates [nodeCount] (default 250) simultaneous
  /// vector shapes (`RectNode`, `EllipseNode`, and 10-vertex `PathNode` stars) across 5 layers,
  /// with multi-track keyframe animations (`x`, `y`, `rotation`, `scaleX`, `scaleY`) on every node.
  static Document buildStressTestDocument({int nodeCount = 250}) {
    const double w = 1024;
    const double h = 768;
    const double cx = w / 2;
    const double cy = h / 2;

    final layerChildren = List<List<Node>>.generate(5, (_) => <Node>[]);
    final animations = <String, NodeAnimation>{};

    const palette = <RgbaColor>[
      RgbaColor(0xFF06B6D4),
      RgbaColor(0xFF22D3EE),
      RgbaColor(0xFFF59E0B),
      RgbaColor(0xFFFBBF24),
      RgbaColor(0xFF1E293B),
    ];

    for (var i = 0; i < nodeCount; i++) {
      final id = 'stress_node_$i';
      final layerIdx = i % 5;
      final ringIndex = i ~/ 18;
      final angle = (i * 2.399963229728653) % (2 * math.pi); // Golden angle spiral distribution
      final radius = 36.0 + ringIndex * 24.0;
      final px = (cx + radius * math.cos(angle)).clamp(40.0, w - 40.0);
      final py = (cy + radius * math.sin(angle)).clamp(40.0, h - 40.0);
      final color = palette[i % palette.length];
      final strokeColor = palette[(i + 1) % palette.length];

      Node node;
      if (i % 3 == 0) {
        node = RectNode(
          id: id,
          name: 'Stress Rect $i',
          x: px - 14,
          y: py - 14,
          width: 28,
          height: 28,
          cornerRadius: 6,
          transform: Transform2D(originX: px, originY: py),
          style: ShapeStyle(
            fill: color,
            stroke: strokeColor,
            strokeWidth: 1.5,
          ),
        );
      } else if (i % 3 == 1) {
        node = EllipseNode(
          id: id,
          name: 'Stress Ring $i',
          cx: px,
          cy: py,
          rx: 15,
          ry: 15,
          transform: Transform2D(originX: px, originY: py),
          style: ShapeStyle(
            fill: i.isEven ? null : color,
            stroke: strokeColor,
            strokeWidth: 2.0,
          ),
        );
      } else {
        node = PathNode(
          id: id,
          name: 'Stress Star $i',
          transform: Transform2D(originX: px, originY: py),
          path: PathData.starPolygon(
            cx: px,
            cy: py,
            outerRadius: 16,
            innerRadius: 7,
            points: 5,
          ),
          style: ShapeStyle(
            fill: color,
            stroke: const RgbaColor(0xFF0D1014),
            strokeWidth: 1.2,
          ),
        );
      }

      layerChildren[layerIdx].add(node);

      final dx = 28.0 * math.cos(angle);
      final dy = 28.0 * math.sin(angle);
      final targetRot = (i.isEven ? 180.0 : -180.0);

      animations[id] = NodeAnimation({
        AnimProperty.x: Track(
          AnimProperty.x,
          [
            const Keyframe(0.0, 0.0, easing: Easing.easeInOut),
            Keyframe(1.5, dx, easing: Easing.easeInOut),
            const Keyframe(3.0, 0.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.y: Track(
          AnimProperty.y,
          [
            const Keyframe(0.0, 0.0, easing: Easing.easeInOut),
            Keyframe(1.5, dy, easing: Easing.easeInOut),
            const Keyframe(3.0, 0.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          [
            const Keyframe(0.0, 0.0, easing: Easing.linear),
            Keyframe(3.0, targetRot, easing: Easing.linear),
          ],
        ),
        AnimProperty.scaleX: Track(
          AnimProperty.scaleX,
          const [
            Keyframe(0.0, 0.85, easing: Easing.easeInOut),
            Keyframe(1.5, 1.2, easing: Easing.easeInOut),
            Keyframe(3.0, 0.85, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.scaleY: Track(
          AnimProperty.scaleY,
          const [
            Keyframe(0.0, 0.85, easing: Easing.easeInOut),
            Keyframe(1.5, 1.2, easing: Easing.easeInOut),
            Keyframe(3.0, 0.85, easing: Easing.easeInOut),
          ],
        ),
      });
    }

    return Document(
      width: w,
      height: h,
      background: const RgbaColor(0xFF0D1014),
      duration: 3.0,
      fps: 60.0,
      root: GroupNode(
        id: Document.rootId,
        name: 'Root',
        children: [
          for (var l = 0; l < 5; l++)
            GroupNode(
              id: 'stress_layer_$l',
              name: 'Benchmark Layer ${l + 1} (${layerChildren[l].length} nodes)',
              children: List.unmodifiable(layerChildren[l]),
            ),
        ],
      ),
      animations: animations,
    );
  }

  /// Complex Vector Elements Stress Scene:
  /// Tests heavy per-element geometric complexity rather than simple primitive count:
  /// 1. 24 High-Density Cubic Bezier Wave & Mandala Splines (64 `CubicTo` segments each = 1,536 cubic curves).
  /// 2. 20 Compound `evenOdd` Multi-Contour Precision Gears (outer 36-tooth gear + inner hollow cutout sub-path).
  /// 3. 20 Dense Freehand S Pen Calligraphy Strokes (180 vertices + retained `StrokeSample`s each = 3,600 vertices).
  /// 4. 6 Deeply Nested 3-Level Hierarchical Rig Assemblies (Root Layer -> Parent Arm -> Child Joint -> Grandchild Rotor)
  ///    where every level in the hierarchy is simultaneously animated across 8 channels (`x`, `y`, `rotation`,
  ///    `scaleX`, `scaleY`, `opacity`, `fill`, `stroke`, `strokeWidth`).
  static Document buildComplexElementsStressDocument() {
    const double w = 1024;
    const double h = 768;
    const double cx = w / 2;
    const double cy = h / 2;

    final animations = <String, NodeAnimation>{};

    // --- 1. High-Density Cubic Bezier Mandala & Ribbon Splines (24 complex cubic paths, 64 CubicTo segs each) ---
    final cubicSplines = <Node>[];
    for (var i = 0; i < 24; i++) {
      final id = 'complex_cubic_spline_$i';
      final baseRadius = 70.0 + i * 13.0;
      const segCount = 64;
      final segments = <PathSegment>[];

      for (var s = 0; s <= segCount; s++) {
        final theta0 = (s / segCount) * 2 * math.pi;
        final theta1 = ((s + 1) / segCount) * 2 * math.pi;
        final wave0 = 18.0 * math.sin(theta0 * 8 + i);
        final wave1 = 18.0 * math.sin(theta1 * 8 + i);
        final r0 = baseRadius + wave0;
        final r1 = baseRadius + wave1;

        final p0 = Vec2(cx + r0 * math.cos(theta0), cy + r0 * math.sin(theta0));
        final p3 = Vec2(cx + r1 * math.cos(theta1), cy + r1 * math.sin(theta1));

        if (s == 0) {
          segments.add(MoveTo(p0));
        }
        if (s < segCount) {
          final midAngleA = theta0 + (theta1 - theta0) * 0.33;
          final midAngleB = theta0 + (theta1 - theta0) * 0.66;
          final c1 = Vec2(
            cx + (r0 + 22) * math.cos(midAngleA),
            cy + (r0 + 22) * math.sin(midAngleA),
          );
          final c2 = Vec2(
            cx + (r1 - 22) * math.cos(midAngleB),
            cy + (r1 - 22) * math.sin(midAngleB),
          );
          segments.add(CubicTo(c1, c2, p3));
        }
      }
      segments.add(const ClosePath());

      cubicSplines.add(
        PathNode(
          id: id,
          name: 'Cubic Mandala Spline ${i + 1} (64 cubics)',
          transform: const Transform2D(originX: cx, originY: cy),
          opacity: 0.85,
          path: PathData(List.unmodifiable(segments)),
          style: ShapeStyle(
            fill: null,
            stroke: i.isEven ? const RgbaColor(0xFF06B6D4) : const RgbaColor(0xFFF59E0B),
            strokeWidth: 1.8,
            strokeCap: StrokeCap.round,
            strokeJoin: StrokeJoin.round,
          ),
        ),
      );

      animations[id] = NodeAnimation({
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          [
            const Keyframe(0.0, 0.0, easing: Easing.easeInOut),
            Keyframe(1.5, i.isEven ? 95.0 : -95.0, easing: Easing.easeInOut),
            const Keyframe(3.0, 0.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.scaleX: Track(
          AnimProperty.scaleX,
          const [
            Keyframe(0.0, 0.92, easing: Easing.easeInOut),
            Keyframe(1.5, 1.08, easing: Easing.easeInOut),
            Keyframe(3.0, 0.92, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.scaleY: Track(
          AnimProperty.scaleY,
          const [
            Keyframe(0.0, 0.92, easing: Easing.easeInOut),
            Keyframe(1.5, 1.08, easing: Easing.easeInOut),
            Keyframe(3.0, 0.92, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.stroke: Track(
          AnimProperty.stroke,
          [
            Keyframe(0.0, const RgbaColor(0xFF06B6D4).value.toDouble(), easing: Easing.easeInOut),
            Keyframe(1.5, const RgbaColor(0xFFF59E0B).value.toDouble(), easing: Easing.easeInOut),
            Keyframe(3.0, const RgbaColor(0xFF22D3EE).value.toDouble(), easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.strokeWidth: Track(
          AnimProperty.strokeWidth,
          const [
            Keyframe(0.0, 1.5, easing: Easing.easeInOut),
            Keyframe(1.5, 3.2, easing: Easing.easeInOut),
            Keyframe(3.0, 1.5, easing: Easing.easeInOut),
          ],
        ),
      });
    }

    // --- 2. Compound `evenOdd` Multi-Contour Precision Gears (20 compound gears, 96 segments each) ---
    final compoundGears = <Node>[];
    for (var g = 0; g < 20; g++) {
      final id = 'complex_compound_gear_$g';
      final angle = (g / 20) * 2 * math.pi;
      final gx = cx + 260 * math.cos(angle);
      final gy = cy + 210 * math.sin(angle);

      // Outer 24-tooth gear contour + inner hollow bore sub-path
      final outerGear = PathData.starPolygon(
        cx: gx,
        cy: gy,
        outerRadius: 34,
        innerRadius: 25,
        points: 24,
      );
      final innerHole = PathData.ellipse(gx, gy, 13, 13);
      final compoundPath = outerGear + innerHole;

      compoundGears.add(
        PathNode(
          id: id,
          name: 'Compound EvenOdd Gear ${g + 1}',
          transform: Transform2D(originX: gx, originY: gy),
          path: compoundPath,
          style: ShapeStyle(
            fill: g.isEven ? const RgbaColor(0xFF11262E) : const RgbaColor(0xFF291F0E),
            stroke: g.isEven ? const RgbaColor(0xFF22D3EE) : const RgbaColor(0xFFFBBF24),
            strokeWidth: 1.5,
            fillRule: FillRule.evenOdd,
          ),
        ),
      );

      animations[id] = NodeAnimation({
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          [
            const Keyframe(0.0, 0.0, easing: Easing.linear),
            Keyframe(3.0, g.isEven ? 360.0 : -360.0, easing: Easing.linear),
          ],
        ),
        AnimProperty.fill: Track(
          AnimProperty.fill,
          [
            Keyframe(0.0, const RgbaColor(0xFF11262E).value.toDouble()),
            Keyframe(1.5, const RgbaColor(0xFF291F0E).value.toDouble()),
            Keyframe(3.0, const RgbaColor(0xFF11262E).value.toDouble()),
          ],
        ),
        AnimProperty.opacity: Track(
          AnimProperty.opacity,
          const [
            Keyframe(0.0, 0.7, easing: Easing.easeInOut),
            Keyframe(1.5, 1.0, easing: Easing.easeInOut),
            Keyframe(3.0, 0.7, easing: Easing.easeInOut),
          ],
        ),
      });
    }

    // --- 3. High-Vertex Freehand S Pen Calligraphy Ribbons (20 strokes, 160 vertices + raw samples each) ---
    final freehandRibbons = <Node>[];
    for (var s = 0; s < 20; s++) {
      final id = 'complex_freehand_ribbon_$s';
      final yBase = 80.0 + s * 32.0;
      final polyPts = <Vec2>[];
      final rawSamples = <StrokeSample>[];

      for (var p = 0; p < 80; p++) {
        final t = p / 79.0;
        final x = 120.0 + t * 780.0;
        final y = yBase + math.sin(t * math.pi * 4 + s) * 22.0;
        final thick = 2.0 + 4.5 * math.sin(t * math.pi);
        polyPts.add(Vec2(x, y - thick));
        rawSamples.add(StrokeSample(x: x, y: y, pressure: (thick / 6.5).clamp(0.1, 1.0), timeMs: p * 8));
      }
      for (var p = 79; p >= 0; p--) {
        final t = p / 79.0;
        final x = 120.0 + t * 780.0;
        final y = yBase + math.sin(t * math.pi * 4 + s) * 22.0;
        final thick = 2.0 + 4.5 * math.sin(t * math.pi);
        polyPts.add(Vec2(x, y + thick));
      }

      freehandRibbons.add(
        PathNode(
          id: id,
          name: 'S-Pen Calligraphy Ribbon ${s + 1} (160 pts)',
          transform: Transform2D(originX: cx, originY: yBase),
          opacity: 0.65,
          path: PathData.polyline(polyPts, closed: true),
          samples: List.unmodifiable(rawSamples),
          style: ShapeStyle(
            fill: s.isEven ? const RgbaColor(0xFF06B6D4) : const RgbaColor(0xFFF59E0B),
          ),
        ),
      );

      animations[id] = NodeAnimation({
        AnimProperty.x: Track(
          AnimProperty.x,
          [
            const Keyframe(0.0, -35.0, easing: Easing.easeInOut),
            Keyframe(1.5, s.isEven ? 35.0 : -15.0, easing: Easing.easeInOut),
            const Keyframe(3.0, -35.0, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.y: Track(
          AnimProperty.y,
          const [
            Keyframe(0.0, -12.0, easing: Easing.easeInOut),
            Keyframe(1.5, 12.0, easing: Easing.easeInOut),
            Keyframe(3.0, -12.0, easing: Easing.easeInOut),
          ],
        ),
      });
    }

    // --- 4. Deeply Nested 3-Level Hierarchical Articulated Rigs (6 rigs x 3 nested animated levels) ---
    final nestedRigs = <Node>[];
    for (var r = 0; r < 6; r++) {
      final angle = (r / 6) * 2 * math.pi;
      final rx = cx + 160 * math.cos(angle);
      final ry = cy + 160 * math.sin(angle);

      final parentGroupId = 'rig_parent_group_$r';
      final childGroupId = 'rig_child_group_$r';
      final rotorBladeId = 'rig_grandchild_rotor_$r';

      final rotorBlade = PathNode(
        id: rotorBladeId,
        name: 'Articulated Rotor Blade ${r + 1}',
        transform: Transform2D(originX: rx, originY: ry),
        path: PathData.starPolygon(
          cx: rx,
          cy: ry,
          outerRadius: 42,
          innerRadius: 12,
          points: 12,
        ),
        style: const ShapeStyle(
          fill: RgbaColor(0xFFF59E0B),
          stroke: RgbaColor(0xFFFFFFFF),
          strokeWidth: 1.5,
        ),
      );

      final childGroup = GroupNode(
        id: childGroupId,
        name: 'Articulated Joint ${r + 1}',
        transform: Transform2D(originX: rx, originY: ry),
        children: [rotorBlade],
      );

      final parentGroup = GroupNode(
        id: parentGroupId,
        name: 'Kinematic Arm ${r + 1}',
        transform: const Transform2D(originX: cx, originY: cy),
        children: [childGroup],
      );

      nestedRigs.add(parentGroup);

      animations[parentGroupId] = NodeAnimation({
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          const [
            Keyframe(0.0, 0.0, easing: Easing.easeInOut),
            Keyframe(1.5, 120.0, easing: Easing.easeInOut),
            Keyframe(3.0, 360.0, easing: Easing.easeInOut),
          ],
        ),
      });
      animations[childGroupId] = NodeAnimation({
        AnimProperty.scaleX: Track(
          AnimProperty.scaleX,
          const [
            Keyframe(0.0, 0.8, easing: Easing.easeInOut),
            Keyframe(1.5, 1.35, easing: Easing.easeInOut),
            Keyframe(3.0, 0.8, easing: Easing.easeInOut),
          ],
        ),
        AnimProperty.scaleY: Track(
          AnimProperty.scaleY,
          const [
            Keyframe(0.0, 0.8, easing: Easing.easeInOut),
            Keyframe(1.5, 1.35, easing: Easing.easeInOut),
            Keyframe(3.0, 0.8, easing: Easing.easeInOut),
          ],
        ),
      });
      animations[rotorBladeId] = NodeAnimation({
        AnimProperty.rotation: Track(
          AnimProperty.rotation,
          const [
            Keyframe(0.0, 0.0, easing: Easing.linear),
            Keyframe(3.0, -720.0, easing: Easing.linear),
          ],
        ),
      });
    }

    return Document(
      width: w,
      height: h,
      background: const RgbaColor(0xFF0D1014),
      duration: 3.0,
      fps: 60.0,
      root: GroupNode(
        id: Document.rootId,
        name: 'Root',
        children: [
          GroupNode(
            id: 'layer_complex_ribbons',
            name: 'Freehand Calligraphy Ribbons (3,200 pts)',
            children: List.unmodifiable(freehandRibbons),
          ),
          GroupNode(
            id: 'layer_complex_splines',
            name: '64-Segment Cubic Bezier Mandalas (1,536 cubics)',
            children: List.unmodifiable(cubicSplines),
          ),
          GroupNode(
            id: 'layer_complex_gears',
            name: 'Compound EvenOdd Precision Gears',
            children: List.unmodifiable(compoundGears),
          ),
          GroupNode(
            id: 'layer_complex_rigs',
            name: '3-Level Nested Kinematic Rigs',
            children: List.unmodifiable(nestedRigs),
          ),
        ],
      ),
      animations: animations,
    );
  }
}

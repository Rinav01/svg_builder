import 'package:flutter_test/flutter_test.dart';
import 'package:svg_builder/core/core.dart';
import 'package:svg_builder/services/studio_tour_service.dart';
import 'package:svg_builder/ui/editor_controller.dart';
import 'package:svg_builder/ui/tutorial/interactive_tutorial_controller.dart';

void main() {
  group('Native Vector Intro Engine & SampleProjectsCatalog', () {
    test('buildIntroLogoDocument builds multi-layered animated choreography and evaluates cleanly', () {
      final doc = SampleProjectsCatalog.buildIntroLogoDocument();
      expect(doc.width, 960);
      expect(doc.height, 540);
      expect(doc.duration, 3.0);
      expect(doc.animations.isNotEmpty, isTrue);

      for (final t in [0.0, 0.75, 1.5, 2.25, 3.0]) {
        final evaluated = evaluateAt(doc, t);
        expect(evaluated.findById('intro_amber_nib'), isNotNull);
        final cyanOrbit = evaluated.findById('intro_cyan_orbit') as EllipseNode?;
        expect(cyanOrbit, isNotNull);
        expect(cyanOrbit!.style.hasFill, isFalse);
      }
    });

    test('Hollow stroke-only shapes do not hit-test their hollow interior', () {
      const hollowRing = EllipseNode(
        id: 'hollow_ring',
        cx: 200,
        cy: 200,
        rx: 100,
        ry: 100,
        style: ShapeStyle(
          fill: null,
          stroke: RgbaColor(0xFF06B6D4),
          strokeWidth: 4,
        ),
      );
      final doc = Document().insertNode(
        const GroupNode(id: 'layer_1', children: [hollowRing]),
      );

      // Center of hollow ring (200, 200) should NOT hit the ring!
      expect(doc.hitTest(const Vec2(200, 200)), isNull);
      // Perimeter at (300, 200) SHOULD hit the ring stroke!
      expect(doc.hitTest(const Vec2(300, 200))?.id, 'hollow_ring');
    });

    test('All SampleProjectsCatalog templates construct and evaluate without error', () {
      expect(SampleProjectsCatalog.templates.length, greaterThanOrEqualTo(3));
      for (final template in SampleProjectsCatalog.templates) {
        final doc = template.builder();
        expect(doc.animations.isNotEmpty, isTrue);
        final midFrame = evaluateAt(doc, doc.duration / 2);
        expect(midFrame.layers.isNotEmpty, isTrue);
      }
    });
  });

  group('Interactive 6-Step Guided Animation Tutorial Lab', () {
    test('InteractiveTutorialController advances through all 6 steps via performCurrentStepDemo', () {
      final starterDoc = SampleProjectsCatalog.buildGuidedTutorialStarterDocument();
      final editor = EditorController(starterDoc);
      final tutorial = InteractiveTutorialController(editor);

      tutorial.startTutorial();
      expect(tutorial.isActive, isTrue);
      expect(tutorial.currentStepIndex, 0);
      expect(tutorial.isCompleted, isFalse);

      // Step 1: Select Hero Cube
      tutorial.performCurrentStepDemo();
      expect(editor.selectedNodeIds, contains('hero_star_box'));
      expect(tutorial.currentStepIndex, 1);

      // Step 2: Pin Start Pose at 0.0s
      tutorial.performCurrentStepDemo();
      expect(editor.getKeyframe('hero_star_box', AnimProperty.x, 0.0), isNotNull);
      expect(editor.getKeyframe('hero_star_box', AnimProperty.rotation, 0.0), isNotNull);
      expect(tutorial.currentStepIndex, 2);

      // Step 3: Scrub Playhead to 1.5s
      tutorial.performCurrentStepDemo();
      expect(editor.currentTime, closeTo(1.5, 1e-2));
      expect(tutorial.currentStepIndex, 3);

      // Step 4: Move & Rotate at 1.5s (Auto-Key)
      tutorial.performCurrentStepDemo();
      expect(editor.getKeyframe('hero_star_box', AnimProperty.x, 1.5), isNotNull);
      expect(editor.getKeyframe('hero_star_box', AnimProperty.rotation, 1.5), isNotNull);
      expect(tutorial.currentStepIndex, 4);

      // Step 5: Enable Onion Skinning
      tutorial.performCurrentStepDemo();
      expect(editor.onionSkinEnabled, isTrue);
      expect(tutorial.currentStepIndex, 5);

      // Step 6: Play Animation
      tutorial.performCurrentStepDemo();
      expect(editor.isPlaying, isTrue);
      expect(tutorial.isCompleted, isTrue);

      editor.pause();
      tutorial.dispose();
      editor.dispose();
    });

    test('keyCurrentPoseForSelected records x, y, rotation, scaleX, and scaleY in a single undo step', () {
      final editor = EditorController();
      final rectId = editor.insertRectangle(const Vec2(50, 50), const Vec2(150, 150));

      editor.seek(1.0);
      editor.keyCurrentPoseForSelected();

      final anim = editor.document.animations[rectId];
      expect(anim, isNotNull);
      expect(anim!.tracks.containsKey(AnimProperty.x), isTrue);
      expect(anim.tracks.containsKey(AnimProperty.y), isTrue);
      expect(anim.tracks.containsKey(AnimProperty.rotation), isTrue);
      expect(anim.tracks.containsKey(AnimProperty.scaleX), isTrue);
      expect(anim.tracks.containsKey(AnimProperty.scaleY), isTrue);

      // Undo removes all 5 keyframes in 1 step
      editor.undo();
      expect(editor.document.animations[rectId], isNull);
      editor.dispose();
    });

    test('Competitor UX features: StarPolygon, ConvertToPath, SimplifyPath, WorkspaceMode, and Auto-Key', () {
      final editor = EditorController();

      // 1. Linearity Move WorkspaceMode switch collapses/expands timeline
      editor.setWorkspaceMode(WorkspaceMode.design);
      expect(editor.workspaceMode, WorkspaceMode.design);
      expect(editor.isTimelineCollapsed, isTrue);

      editor.setWorkspaceMode(WorkspaceMode.animate);
      expect(editor.workspaceMode, WorkspaceMode.animate);
      expect(editor.isTimelineCollapsed, isFalse);

      // 2. Vector Ink Convert Shape to Editable Path
      final rectId = editor.insertRectangle(const Vec2(100, 100), const Vec2(220, 200));
      expect(editor.document.findById(rectId), isA<RectNode>());
      editor.convertSelectedToPath();
      expect(editor.document.findById(rectId), isA<PathNode>());
      expect(editor.currentTool, EditorTool.nodeEdit);

      // 3. StarPolygon generator & RDP Path Simplification
      final starPath = PathData.starPolygon(
        cx: 300,
        cy: 300,
        outerRadius: 80,
        innerRadius: 36,
        points: 5,
      );
      expect(starPath.anchorCount, 10);
      final denseLine = PathData.polyline([
        for (var i = 0; i <= 20; i++) Vec2(i * 10.0, (i % 2) * 0.2),
      ]);
      final simplified = denseLine.simplify(tolerance: 1.5);
      expect(simplified.anchorCount, lessThan(denseLine.anchorCount));

      // 4. Rive Auto-Key automatically pins 0.0s rest pose and t > 0 keyframe on first property edit
      editor.seek(1.5);
      expect(editor.autoKeyEnabled, isTrue);
      editor.updateAnimatableProperty(
        rectId,
        AnimProperty.x,
        140.0,
        (n) => n.withBase(transform: n.transform.copyWith(x: 140.0)),
      );
      expect(editor.getKeyframe(rectId, AnimProperty.x, 0.0)?.value, 0.0);
      expect(editor.getKeyframe(rectId, AnimProperty.x, 1.5)?.value, 140.0);

      editor.dispose();
    });

    test('Universal Guided Tour Flag (StudioTourService) auto-starts once and replays on dedicated button click', () async {
      // 1. First-time user: universal flag is false -> initUniversalTour() auto-starts tour
      StudioTourService.instance.setCompletedForTesting(false);
      expect(StudioTourService.instance.hasCompletedGuidedTour, isFalse);

      final editor1 = EditorController(SampleProjectsCatalog.buildGuidedTutorialStarterDocument());
      final tutorial1 = InteractiveTutorialController(editor1);
      await tutorial1.initUniversalTour();
      expect(tutorial1.isActive, isTrue);
      expect(tutorial1.currentStepIndex, 0);

      // 2. Dismissing (or completing) the tour sets the single universal flag to true
      tutorial1.closeTutorial();
      expect(tutorial1.isActive, isFalse);
      expect(StudioTourService.instance.hasCompletedGuidedTour, isTrue);

      // 3. Subsequent editor sessions do NOT auto-start the tour because hasCompletedGuidedTour is true
      final editor2 = EditorController(SampleProjectsCatalog.buildGuidedTutorialStarterDocument());
      final tutorial2 = InteractiveTutorialController(editor2);
      await tutorial2.initUniversalTour();
      expect(tutorial2.isActive, isFalse);

      // 4. Clicking the dedicated "Take Tour" button calls restartTourExplicitly(), resetting the flag and starting Step 1
      await tutorial2.restartTourExplicitly();
      expect(StudioTourService.instance.hasCompletedGuidedTour, isFalse);
      expect(tutorial2.isActive, isTrue);
      expect(tutorial2.currentStepIndex, 0);

      // 5. Completing all 6 steps automatically marks the universal flag as true
      for (var i = 0; i < 6; i++) {
        tutorial2.performCurrentStepDemo();
      }
      expect(tutorial2.isCompleted, isTrue);
      expect(StudioTourService.instance.hasCompletedGuidedTour, isTrue);

      editor2.pause();
      tutorial1.dispose();
      editor1.dispose();
      tutorial2.dispose();
      editor2.dispose();
    });
  });
}

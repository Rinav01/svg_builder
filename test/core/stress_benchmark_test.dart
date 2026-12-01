import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_builder/core/core.dart';
import 'package:svg_builder/render/document_painter.dart';
import 'package:svg_builder/render/selection_overlay_painter.dart';
import 'package:svg_builder/render/stroke_renderer.dart';
import 'package:svg_builder/ui/editor_controller.dart';

void main() {
  group('120Hz Frame-Budget Stress Benchmark Suite (250 Vector Nodes / 1,250 Tracks)', () {
    test('Benchmark 1: 120 consecutive animation evaluation + full canvas render frames on 250-node scene', () {
      final doc = SampleProjectsCatalog.buildStressTestDocument(nodeCount: 250);
      final controller = EditorController(doc);
      controller.selectOnly('stress_node_42');

      // Warm up caches (Expando<PathData>, Expando<ui.Path>, Expando<Bounds>) on frame 0
      {
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 1024, 768));
        DocumentPainter(
          document: controller.renderedDocument,
          selectedNodeIds: controller.selectedNodeIds,
          showGrid: true,
          drawSelectionHandles: false,
        ).paint(canvas, const Size(1024, 768));
        recorder.endRecording();
      }

      const totalFrames = 120;
      final evalMicrosList = <int>[];
      final paintMicrosList = <int>[];
      final totalFrameMicrosList = <int>[];

      for (var f = 0; f < totalFrames; f++) {
        final t = (f / totalFrames) * doc.duration;
        final frameSw = Stopwatch()..start();

        // 1. Evaluate 250 nodes (1,250 tracks) at timestamp t
        final evalSw = Stopwatch()..start();
        controller.seek(t);
        final rendered = controller.renderedDocument;
        // Simulate 3 other UI panels (Timeline, Inspector, Layers) also reading renderedDocument
        final redundantRead1 = controller.renderedDocument;
        final redundantRead2 = controller.renderedDocument;
        expect(identical(rendered, redundantRead1), isTrue);
        expect(identical(rendered, redundantRead2), isTrue);
        evalSw.stop();

        // 2. Record full DocumentPainter + SelectionOverlayPainter (with Motion Trajectory Curve)
        final paintSw = Stopwatch()..start();
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 1024, 768));
        DocumentPainter(
          document: rendered,
          selectedNodeIds: controller.selectedNodeIds,
          showGrid: true,
          drawSelectionHandles: false,
        ).paint(canvas, const Size(1024, 768));
        SelectionOverlayPainter(
          document: rendered,
          baseDocument: controller.document,
          showMotionPaths: true,
          selectedNodeIds: controller.selectedNodeIds,
          isNodeEditMode: false,
          viewportOffset: Offset.zero,
          viewportScale: 1.0,
        ).paint(canvas, const Size(1024, 768));
        recorder.endRecording();
        paintSw.stop();

        frameSw.stop();
        evalMicrosList.add(evalSw.elapsedMicroseconds);
        paintMicrosList.add(paintSw.elapsedMicroseconds);
        totalFrameMicrosList.add(frameSw.elapsedMicroseconds);
      }

      totalFrameMicrosList.sort();
      final avgEvalMs = evalMicrosList.reduce((a, b) => a + b) / totalFrames / 1000.0;
      final avgPaintMs = paintMicrosList.reduce((a, b) => a + b) / totalFrames / 1000.0;
      final avgTotalMs = totalFrameMicrosList.reduce((a, b) => a + b) / totalFrames / 1000.0;
      final p95TotalMs = totalFrameMicrosList[(totalFrames * 0.95).floor()] / 1000.0;
      final p99TotalMs = totalFrameMicrosList[(totalFrames * 0.99).floor()] / 1000.0;
      final equivalentFps = 1000.0 / math.max(0.01, avgTotalMs);

      debugPrint('====================================================================');
      debugPrint('[STRESS TEST 1] 250 Animated Vector Nodes (1,250 Keyframe Tracks)');
      debugPrint('  • Avg Scene Evaluation (evaluateAt + O(1) cache): ${avgEvalMs.toStringAsFixed(3)} ms');
      debugPrint('  • Avg Canvas + Motion Path Paint (250 shapes)   : ${avgPaintMs.toStringAsFixed(3)} ms');
      debugPrint('  • Avg Total Frame Time (Eval + Paint)           : ${avgTotalMs.toStringAsFixed(3)} ms (120Hz budget = 8.333 ms)');
      debugPrint('  • P95 Frame Time                                : ${p95TotalMs.toStringAsFixed(3)} ms');
      debugPrint('  • P99 Frame Time                                : ${p99TotalMs.toStringAsFixed(3)} ms');
      debugPrint('  • Theoretical Headroom Framerate                : ${equivalentFps.toStringAsFixed(0)} FPS');
      debugPrint('====================================================================');

      // Verify average frame time stays well inside the 8.33ms 120Hz budget!
      expect(avgTotalMs, lessThan(8.33));
      controller.dispose();
    });

    test('Benchmark 2: 120Hz Interactive Transform Drag on 250-node scene triggers 0 intermediate global rebuilds', () {
      final doc = SampleProjectsCatalog.buildStressTestDocument(nodeCount: 250);
      final controller = EditorController(doc);
      controller.selectOnly('stress_node_10');

      var globalListenerCalls = 0;
      var canvasRepaintCalls = 0;
      controller.addListener(() => globalListenerCalls++);
      controller.canvasRepaintNotifier.addListener(() => canvasRepaintCalls++);

      final sw = Stopwatch()..start();
      controller.beginTransformDrag('stress_node_10', const Vec2(500, 380));
      for (var i = 1; i <= 120; i++) {
        controller.updateTransformDrag(
          Vec2(500 + i * 1.5, 380 + math.sin(i * 0.1) * 30),
          snapThresholdDoc: 6.0,
        );
      }
      controller.endTransformDrag();
      sw.stop();

      final avgDragTickUs = sw.elapsedMicroseconds / 120.0;
      debugPrint('====================================================================');
      debugPrint('[STRESS TEST 2] 120Hz Interactive Transform Drag + Smart Guides');
      debugPrint('  • 120 Drag Ticks Total Time      : ${(sw.elapsedMicroseconds / 1000.0).toStringAsFixed(3)} ms');
      debugPrint('  • Avg Latency per 120Hz Drag Tick: ${avgDragTickUs.toStringAsFixed(1)} µs (${(avgDragTickUs / 1000.0).toStringAsFixed(3)} ms)');
      debugPrint('  • Intermediate Global Rebuilds   : ${globalListenerCalls - 1} (1 commit on pointer up)');
      debugPrint('  • Canvas Repaint Signals Fired   : $canvasRepaintCalls');
      debugPrint('====================================================================');

      // Only 1 global notifyListeners call at endTransformDrag()!
      expect(globalListenerCalls, 1);
      expect(canvasRepaintCalls, 120);
      expect(avgDragTickUs / 1000.0, lessThan(2.0));
      controller.dispose();
    });

    test('Benchmark 3: High-frequency Spatial Hit-Testing & Marquee Selection across 250 vector shapes', () {
      final doc = SampleProjectsCatalog.buildStressTestDocument(nodeCount: 250);
      final controller = EditorController(doc);
      final evalDoc = controller.renderedDocument;

      // Warm up Dart VM JIT before measuring steady-state hit-test latency
      for (var i = 0; i < 5; i++) {
        evalDoc.hitTest(Vec2(200.0 + i * 40, 200.0 + i * 30), strokeTolerance: 8.0);
      }

      final swHit = Stopwatch()..start();
      var hits = 0;
      for (var i = 0; i < 120; i++) {
        final pt = Vec2(150.0 + (i * 6) % 700, 120.0 + (i * 5) % 500);
        if (evalDoc.hitTest(pt, strokeTolerance: 8.0) != null) {
          hits++;
        }
      }
      swHit.stop();
      final avgHitUs = swHit.elapsedMicroseconds / 120.0;

      final swMarquee = Stopwatch()..start();
      controller.beginMarquee(const Vec2(200, 150));
      controller.updateMarquee(const Vec2(200, 150), const Vec2(820, 620));
      controller.endMarquee();
      swMarquee.stop();

      debugPrint('====================================================================');
      debugPrint('[STRESS TEST 3] Spatial Hit-Testing & Full-Stage Marquee (250 Nodes)');
      debugPrint('  • Avg Hit-Test Latency (250 shapes) : ${avgHitUs.toStringAsFixed(1)} µs (${(avgHitUs / 1000.0).toStringAsFixed(3)} ms), hits=$hits');
      debugPrint('  • Full-Stage Marquee Selection Time : ${(swMarquee.elapsedMicroseconds / 1000.0).toStringAsFixed(3)} ms (${controller.selectedNodeIds.length} nodes selected)');
      debugPrint('====================================================================');

      // 5.0ms ceiling keeps hit-testing well inside 120Hz budget (8.33ms) even under `--coverage` CI overhead
      expect(avgHitUs / 1000.0, lessThan(5.0));
      expect(controller.selectedNodeIds.length, greaterThan(50));
      controller.dispose();
    });

    test('Benchmark 4: 500-Sample S Pen Pressure-Sensitive Inking & RDP Curve Simplification', () {
      final samples = List<StrokeSample>.generate(500, (i) {
        final t = i / 500.0;
        return StrokeSample(
          x: 100.0 + t * 800.0,
          y: 384.0 + math.sin(t * math.pi * 6) * 140.0,
          pressure: 0.25 + 0.7 * math.sin(t * math.pi),
          tilt: 0.2,
          timeMs: i * 8,
        );
      });

      // Warm up Dart VM JIT before measuring steady-state curve fitting latency
      strokeSamplesToPathData(
        samples.take(32).toList(),
        size: 10.0,
        streamline: 0.5,
        smoothing: 0.5,
      );

      final sw = Stopwatch()..start();
      final fittedPath = strokeSamplesToPathData(
        samples,
        size: 10.0,
        streamline: 0.5,
        smoothing: 0.5,
      );
      sw.stop();

      final fitMs = sw.elapsedMicroseconds / 1000.0;
      debugPrint('====================================================================');
      debugPrint('[STRESS TEST 4] 500-Sample S Pen Stroke Fitting & RDP Simplification');
      debugPrint('  • Raw Input Stylus Samples : ${samples.length} points (4.0 seconds @ 120Hz)');
      debugPrint('  • Output Simplified Anchors: ${fittedPath.anchorCount} vertices');
      debugPrint('  • Total Curve Fit Latency  : ${fitMs.toStringAsFixed(3)} ms');
      debugPrint('====================================================================');

      expect(fittedPath.isEmpty, isFalse);
      expect(fittedPath.anchorCount, lessThan(samples.length));
      // One-shot background Isolate fit on pointer-up; 25ms ceiling prevents shared-CI runner flakes
      expect(fitMs, lessThan(25.0));
    });
  });

  group('Complex Vector Elements Performance Suite (64-Cubic Mandalas, EvenOdd Gears, 3-Level Rigs)', () {
    test('Complex Benchmark 1: 120-frame playback with Onion Skinning (3x scene evaluations & paints per frame)', () {
      final doc = SampleProjectsCatalog.buildComplexElementsStressDocument();
      final controller = EditorController(doc);
      controller.toggleOnionSkin(); // Enables prev (-3f) + current + next (+3f) ghost rendering!
      controller.selectOnly('complex_cubic_spline_8');

      // Count total path segments in a single frame of the complex scene
      var totalSegmentsPerFrame = 0;
      for (final n in doc.walk()) {
        if (n is ShapeNode) {
          totalSegmentsPerFrame += n.toPath().segments.length;
        }
      }

      // Warm up caches on frame 0
      {
        final onion = controller.onionSkinFrames;
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 1024, 768));
        DocumentPainter(
          document: controller.renderedDocument,
          onionPrevDocument: onion.prev,
          onionNextDocument: onion.next,
          selectedNodeIds: controller.selectedNodeIds,
          drawSelectionHandles: false,
        ).paint(canvas, const Size(1024, 768));
        recorder.endRecording();
      }

      const totalFrames = 120;
      final evalAndOnionMicros = <int>[];
      final paintMicros = <int>[];
      final totalFrameMicros = <int>[];

      for (var f = 0; f < totalFrames; f++) {
        final t = (f / totalFrames) * doc.duration;
        final frameSw = Stopwatch()..start();

        // 1. Evaluate current frame + previous onion frame + next onion frame
        final evalSw = Stopwatch()..start();
        controller.seek(t);
        final rendered = controller.renderedDocument;
        final onion = controller.onionSkinFrames;
        evalSw.stop();

        // 2. Paint all 3 temporal passes (prev ghost + next ghost + live complex scene)
        final paintSw = Stopwatch()..start();
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 1024, 768));
        DocumentPainter(
          document: rendered,
          onionPrevDocument: onion.prev,
          onionNextDocument: onion.next,
          selectedNodeIds: controller.selectedNodeIds,
          drawSelectionHandles: false,
        ).paint(canvas, const Size(1024, 768));
        recorder.endRecording();
        paintSw.stop();

        frameSw.stop();
        evalAndOnionMicros.add(evalSw.elapsedMicroseconds);
        paintMicros.add(paintSw.elapsedMicroseconds);
        totalFrameMicros.add(frameSw.elapsedMicroseconds);
      }

      totalFrameMicros.sort();
      final avgEvalMs = evalAndOnionMicros.reduce((a, b) => a + b) / totalFrames / 1000.0;
      final avgPaintMs = paintMicros.reduce((a, b) => a + b) / totalFrames / 1000.0;
      final avgTotalMs = totalFrameMicros.reduce((a, b) => a + b) / totalFrames / 1000.0;
      final p95TotalMs = totalFrameMicros[(totalFrames * 0.95).floor()] / 1000.0;

      debugPrint('====================================================================');
      debugPrint('[COMPLEX BENCHMARK 1] Heavy Vector Rig + Onion Skinning (3x Temporal Passes)');
      debugPrint('  • Vector Segments per Single Frame : $totalSegmentsPerFrame segments (${totalSegmentsPerFrame * 3} painted/frame w/ Onion Skin)');
      debugPrint('  • Avg 3-Frame Evaluation (Cur+Onion): ${avgEvalMs.toStringAsFixed(3)} ms');
      debugPrint('  • Avg 3-Pass Complex Canvas Paint  : ${avgPaintMs.toStringAsFixed(3)} ms');
      debugPrint('  • Avg Total Frame Time             : ${avgTotalMs.toStringAsFixed(3)} ms (120Hz budget = 8.333 ms)');
      debugPrint('  • P95 Frame Time                   : ${p95TotalMs.toStringAsFixed(3)} ms');
      debugPrint('====================================================================');

      expect(avgTotalMs, lessThan(8.33));
      controller.dispose();
    });

    test('Complex Benchmark 2: 120Hz Direct Bezier Node Editing on a 64-Cubic-Segment (193-Handle) Mandala Spline', () {
      final doc = SampleProjectsCatalog.buildComplexElementsStressDocument();
      final controller = EditorController(doc);
      controller.currentTool = EditorTool.nodeEdit;
      controller.selectOnly('complex_cubic_spline_12');

      final targetNode = controller.document.findById('complex_cubic_spline_12') as PathNode;
      final handles = PathNodeEditHelper.getHandles(targetNode.path);
      final tangents = PathNodeEditHelper.getControlTangents(targetNode.path);
      expect(handles.length, greaterThanOrEqualTo(190));
      expect(tangents.length, greaterThanOrEqualTo(128));

      // Drag cubic control handle #45 across 120 ticks at 120Hz and render the 193-handle node overlay each frame
      final handleToDrag = handles[45];
      controller.beginPathNodeDrag('complex_cubic_spline_12', handleToDrag);

      final dragAndOverlayMicros = <int>[];
      for (var i = 1; i <= 120; i++) {
        final sw = Stopwatch()..start();
        controller.updatePathNodeDrag(
          Vec2(handleToDrag.position.x + i * 0.5, handleToDrag.position.y - i * 0.4),
        );

        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 1024, 768));
        SelectionOverlayPainter(
          document: controller.renderedDocument,
          baseDocument: controller.document,
          showMotionPaths: true,
          selectedNodeIds: controller.selectedNodeIds,
          isNodeEditMode: true,
          viewportOffset: Offset.zero,
          viewportScale: 1.0,
        ).paint(canvas, const Size(1024, 768));
        recorder.endRecording();
        sw.stop();
        dragAndOverlayMicros.add(sw.elapsedMicroseconds);
      }
      controller.endPathNodeDrag();

      final avgNodeEditMs = dragAndOverlayMicros.reduce((a, b) => a + b) / 120.0 / 1000.0;
      debugPrint('====================================================================');
      debugPrint('[COMPLEX BENCHMARK 2] 120Hz Direct Bezier Node Editing (193 Handles + 128 Tangent Arms)');
      debugPrint('  • Active Editable Handles on Path : ${handles.length} handles (${tangents.length} tangent lines)');
      debugPrint('  • Avg 120Hz Handle Drag + Overlay : ${avgNodeEditMs.toStringAsFixed(3)} ms / tick');
      debugPrint('====================================================================');

      expect(avgNodeEditMs, lessThan(4.0));
      controller.dispose();
    });

    test('Complex Benchmark 3: Deep 3-Level Nested Rig Hit-Testing, Transform Drag & Lottie/SVG Compilation', () {
      final doc = SampleProjectsCatalog.buildComplexElementsStressDocument();
      final controller = EditorController(doc);
      controller.seek(1.25); // Mid-animation where all 3 parent-child-grandchild levels are rotated & scaled

      // 1. Transform drag on deeply nested 3-level grandchild rotor at t = 1.25s (Auto-Key active)
      controller.selectOnly('rig_grandchild_rotor_2');
      final dragSw = Stopwatch()..start();
      controller.beginTransformDrag('rig_grandchild_rotor_2', const Vec2(400, 300));
      for (var i = 1; i <= 60; i++) {
        controller.updateTransformDrag(Vec2(400 + i * 2.0, 300 + i * 1.5), snapThresholdDoc: 6.0);
      }
      controller.endTransformDrag();
      dragSw.stop();
      final avgNestedDragUs = dragSw.elapsedMicroseconds / 60.0;

      // 2. Hit-test across compound evenOdd gears and 64-cubic mandalas at t = 1.25s
      final evalDoc = controller.renderedDocument;
      final hitSw = Stopwatch()..start();
      var complexHits = 0;
      for (var i = 0; i < 60; i++) {
        final angle = (i / 60) * 2 * math.pi;
        // Probe along the compound gear ring (radius 260x210)
        final pt = Vec2(512 + 260 * math.cos(angle), 384 + 210 * math.sin(angle));
        if (evalDoc.hitTest(pt, strokeTolerance: 6.0) != null) {
          complexHits++;
        }
      }
      hitSw.stop();
      final avgComplexHitMs = hitSw.elapsedMicroseconds / 60.0 / 1000.0;

      // 3. Compile the entire complex rig (1,536 cubics + 20 compound gears + 3,200-pt ribbons + nested rigs) to Lottie & SVG
      final lottieSw = Stopwatch()..start();
      final lottieJson = LottieExporter.export(controller.document);
      lottieSw.stop();

      final svgSw = Stopwatch()..start();
      final svgXml = exportSvg(evalDoc);
      svgSw.stop();

      debugPrint('====================================================================');
      debugPrint('[COMPLEX BENCHMARK 3] 3-Level Nested Rig Drag, Compound Hit-Test & Export');
      debugPrint('  • Avg 3-Level Nested Auto-Key Drag : ${avgNestedDragUs.toStringAsFixed(1)} µs / tick');
      debugPrint('  • Avg Complex Cubic/EvenOdd HitTest: ${avgComplexHitMs.toStringAsFixed(3)} ms (hits=$complexHits/60)');
      debugPrint('  • Lottie JSON Compile Time         : ${(lottieSw.elapsedMicroseconds / 1000.0).toStringAsFixed(2)} ms (${(lottieJson.length / 1024).toStringAsFixed(1)} KB)');
      debugPrint('  • SVG 1.1 XML Compile Time         : ${(svgSw.elapsedMicroseconds / 1000.0).toStringAsFixed(2)} ms (${(svgXml.length / 1024).toStringAsFixed(1)} KB)');
      debugPrint('====================================================================');

      expect(avgNestedDragUs / 1000.0, lessThan(2.0));
      expect(avgComplexHitMs, lessThan(5.0));
      expect(lottieJson.isNotEmpty, isTrue);
      expect(svgXml.isNotEmpty, isTrue);
      controller.dispose();
    });
  });
}

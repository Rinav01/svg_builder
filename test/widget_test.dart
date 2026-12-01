import 'package:flutter/material.dart' hide Easing;
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_builder/core/core.dart';
import 'package:svg_builder/main.dart';
import 'package:svg_builder/ui/color_picker_dialog.dart';
import 'package:svg_builder/ui/easing_picker_dialog.dart';
import 'package:svg_builder/ui/editor_controller.dart';
import 'package:svg_builder/ui/theme/studio_theme.dart';
import 'package:svg_builder/ui/widgets/canvas_navigator_minimap.dart';
import 'package:svg_builder/ui/widgets/studio_feedback.dart';
import 'package:svg_builder/ui/widgets/studio_icons.dart';
import 'package:svg_builder/ui/widgets/studio_loaders.dart';
import 'package:svg_builder/ui/widgets/stylus_slider_pod.dart';

void main() {
  testWidgets('App loads editor screen', (WidgetTester tester) async {
    // Provide a desktop/tablet viewport size so panels don't overflow
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const SvgBuilderApp());
    expect(find.text('SVG BUILDER'), findsOneWidget);
    expect(find.text('PRO STUDIO'), findsOneWidget);

    // Tap SKIP to enter Home Dashboard directly
    await tester.tap(find.text('SKIP →'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('SVG Builder'), findsOneWidget);
    expect(find.text('New File'), findsOneWidget);
  });

  testWidgets('StudioIcon renders all custom vector glyphs cleanly', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: StudioTheme.darkTheme,
        home: Scaffold(
          body: Wrap(
            children: [
              for (final type in StudioIconType.values)
                StudioIcon(type, size: 18, color: StudioTheme.accentCyanBright),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(StudioIcon), findsNWidgets(StudioIconType.values.length));
  });

  testWidgets('ColorPickerDialog and EasingPickerDialog render GlassPod studios cleanly', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: StudioTheme.darkTheme,
        home: const Scaffold(
          body: ColorPickerDialog(
            initialColor: RgbaColor(0xFF6366F1),
            documentColors: [RgbaColor(0xFFF43F5E)],
          ),
        ),
      ),
    );
    expect(find.text('Color Studio'), findsOneWidget);
    expect(find.text('Apply Color'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: StudioTheme.darkTheme,
        home: const Scaffold(
          body: EasingPickerDialog(initialEasing: Easing.easeInOut),
        ),
      ),
    );
    expect(find.text('Easing Curve Studio'), findsOneWidget);
    expect(find.text('Bounce'), findsOneWidget);
    await tester.tap(find.text('Bounce'));
    await tester.pump();
    expect(find.text('Apply Curve'), findsOneWidget);
  });

  testWidgets('Custom studio skeletonizers and StudioVectorSpinner render cleanly', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: StudioTheme.darkTheme,
        home: const Scaffold(
          body: StudioProjectGridSkeleton(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StudioShimmer), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        theme: StudioTheme.darkTheme,
        home: const Scaffold(
          body: StudioCodeInspectorSkeleton(),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(StudioVectorSpinner), findsOneWidget);
  });

  testWidgets('StudioToast renders floating GlassPod pill and dismisses cleanly', (WidgetTester tester) async {
    var actionTapped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: StudioTheme.darkTheme,
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () {
                StudioToast.show(
                  context,
                  'Exported SVG to /studio/logo.svg',
                  tone: StudioToastTone.success,
                  actionLabel: 'Undo',
                  onAction: () => actionTapped = true,
                );
              },
              child: const Text('Trigger Toast'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Trigger Toast'));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('Exported SVG to /studio/logo.svg'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);

    await tester.tap(find.text('Undo'));
    await tester.pump();
    expect(actionTapped, isTrue);
    expect(find.text('Exported SVG to /studio/logo.svg'), findsNothing);
    StudioToast.dismiss();
  });

  testWidgets('Phase 2 Editor upgrades: StylusSliderPod, NavigatorMinimap, Constrain & Speed', (WidgetTester tester) async {
    final doc = SampleProjectsCatalog.buildGuidedTutorialStarterDocument();
    final ctrl = EditorController(doc);
    addTearDown(ctrl.dispose);

    // 1. Document colors extraction
    final docColors = ctrl.extractDocumentColors();
    expect(docColors, isNotEmpty);

    // 2. Playback speed cycling (1.0 -> 0.5 -> 0.25 -> 2.0 -> 1.0)
    expect(ctrl.playbackSpeed, 1.0);
    ctrl.cyclePlaybackSpeed();
    expect(ctrl.playbackSpeed, 0.5);
    ctrl.cyclePlaybackSpeed();
    expect(ctrl.playbackSpeed, 0.25);
    ctrl.cyclePlaybackSpeed();
    expect(ctrl.playbackSpeed, 2.0);

    // 3. 1:1 Constrain proportions locks shape drag to square
    ctrl.toggleConstrainProportions();
    expect(ctrl.constrainProportions, isTrue);
    ctrl.beginShape(const Vec2(100, 100));
    ctrl.updateShape(const Vec2(220, 140));
    expect(ctrl.shapeDragCurrent!.x - 100, closeTo(120, 1e-6));
    expect(ctrl.shapeDragCurrent!.y - 100, closeTo(120, 1e-6));

    // 4. StylusSliderPod & CanvasNavigatorMinimap render cleanly
    await tester.pumpWidget(
      MaterialApp(
        theme: StudioTheme.darkTheme,
        home: Scaffold(
          body: Row(
            children: [
              StylusSliderPod(controller: ctrl),
              const SizedBox(width: 16),
              CanvasNavigatorMinimap(
                document: doc,
                viewportSize: const Size(1280, 800),
                viewportOffset: const Offset(-200, -150),
                viewportScale: 2.0,
                onPanToDocCenter: (_) {},
                onDismiss: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.byType(StylusSliderPod), findsOneWidget);
    expect(find.byType(CanvasNavigatorMinimap), findsOneWidget);
    expect(find.text('NAVIGATOR'), findsOneWidget);
    expect(find.text('200%'), findsOneWidget);
  });
}

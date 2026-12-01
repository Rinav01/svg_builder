import 'package:flutter/material.dart' hide Easing;
import 'package:flutter_test/flutter_test.dart';
import 'package:svg_builder/core/core.dart';
import 'package:svg_builder/main.dart';
import 'package:svg_builder/ui/color_picker_dialog.dart';
import 'package:svg_builder/ui/easing_picker_dialog.dart';
import 'package:svg_builder/ui/theme/studio_theme.dart';
import 'package:svg_builder/ui/widgets/studio_icons.dart';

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

    // Tap SKIP to enter Intro Engine (uses continuous 60/120Hz Ticker, so use pump with duration)
    await tester.tap(find.text('SKIP →'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('LIVE VECTOR INTRO ENGINE'), findsOneWidget);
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
}

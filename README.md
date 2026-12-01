# SVG Builder (Pro Studio)

A professional, tablet-first vector graphics illustration and keyframe motion studio built with **Flutter**, engineered for **120Hz Android Tablets (API 29+) with S Pen / active stylus**.

SVG Builder bridges the gap between **Linearity Curve / Move**, **Procreate Dreams**, **Affinity Designer 2 iPad**, and **Rive** on Android tablets—combining 120Hz pressure-sensitive stylus inking, background Isolate curve fitting, direct cubic Bezier node editing, a multi-track keyframe dope-sheet with auto-keying and onion skinning, local-first SQLite persistence, and a split-screen interactive developer handoff studio (Bodymovin Lottie JSON, standalone SVG 1.1, high-res 1x/2x/4x PNG, and `.svgb` bundles).

---

## Key Features

### 1. Carbon Graphite + Smoked Glassmorphism Studio UI (`StudioTheme` & `GlassPod`)
- **Full-Bleed Infinite Canvas + Floating Island Pods:** The vector canvas fills 100% of the screen underneath floating smoked-glass islands (**Floating Top Studio Island Bar**, **Floating Left Stylus Tool Capsule**, **Procreate-Style Vertical Brush/Opacity Sliders**, **Floating Right Inspector Pod**, **Floating Bottom Timeline Dope-Sheet Pod**, and **Floating Canvas HUD Pills**).
- **Carbon Graphite + Electric Indigo + Coral-Rose Palette:**
  - **85% Carbon Graphite Neutral Foundation:** `#0B0C0E` dot-matrix canvas void, `#121317` panel surface, `#191B20` elevated tonal fill, and `#DE181A22` → `#CC111217` translucent smoked glass gradient with `1px` `#22FFFFFF` specular rims.
  - **12% Electric Indigo / Periwinkle (`#6366F1` / `#818CF8`):** Active tools, screen-space selection gizmos, cubic Bezier tangent arms, wireframe outlines, and on-canvas motion trajectory curves.
  - **3% Coral-Rose Focal Accent (`#F43F5E` / `#FB7185`):** Keyframe diamonds (`◆`), `● Auto-Key` recording indicator, Play button, slow-mo speed indicator, and primary CTAs.
- **Bundled Offline Typography & Bespoke Vector Icons:** Offline **Inter** variable UI font + **JetBrains Mono** tabular monospace readouts paired with 32 custom pure-vector `StudioIcons` (`lib/ui/widgets/studio_icons.dart`).
- **Floating Smoked-Glass Toasts & Tactile Haptics (`StudioToast` & `StudioHaptics`):** Top-center `GlassPod` overlay toasts that never cover the bottom Timeline dock, paired with `HapticFeedback` micro-ticks across gestures, tool switches, alignment, and keyframe actions.
- **120Hz-Safe Adaptive Frosted Blur (`GlassPod`):** Renders optical `BackdropFilter` blur (`sigma: 14`) during normal editing and automatically bypasses framebuffer blur passes during active 120Hz stylus strokes or >80-node stress playback.

### 2. Pre-Warmed Splash & Full-Viewport Tablet Dashboard (`SplashScreen` & `HomeScreen`)
- **Pre-Warmed Animated Splash (`SplashScreen`):** 3.2-second glowing gradient progress bar with live percentage readout, orbiting Bezier node accents, engine telemetry chip, and background pre-warming of `StudioTourService`, Drift SQLite projects, and Isolate thumbnail decoding—morphing smoothly into the Dashboard via `Hero(tag: 'studio_brand_mark')` with zero post-splash skeleton flash.
- **Left Floating Workspace Rail (`HomeScreen`):** On tablet landscape (`>= 960dp`), a `212dp` floating `GlassPod` rail provides 1-tap workspace filtering (**All Files**, **Animated**, **Static Vectors**, and a dedicated full-grid **Templates** browser), Quick Actions (`Artboard Presets`, `Import .svg / .svgb`), and a pinned Guided Lab & Shortcuts card (collapsing cleanly into horizontal filter chips on `< 960dp`).
- **Editorial Hero Row + Adaptive Gallery:** Features a **Continue Working** spotlight card with large live vector preview paired with a **Quick Start 2×2 Bento** (`Tablet 4:3`, `Motion 16:9`, `Emblem 1:1`, `Import File`), followed by a 3-column Recent Files gallery with an integrated **`+ New Vector Canvas`** card, **Sort Pill** (`Recent`, `Name`, `Oldest`), **Grid / Compact List Toggle**, **GlassPod New Artboard Studio**, and a slim bottom Studio Status footer.
- **Gallery Batch Multi-Select Mode:** Long-press any project card (or tap `Select`) to enter multi-select mode with glowing Electric Indigo selection rims and a floating smoked-glass batch bar (`Select All` / `Clear`, `Duplicate`, `Delete`, `Done`).
- **Custom Loaders & Skeletonizers (`studio_loaders.dart`):** 120Hz metallic `StudioShimmer`, `StudioVectorSpinner`, `StudioProjectGridSkeleton`, and `StudioCodeInspectorSkeleton`.

### 3. Stylus-First & Market-Benchmarked Editor Ergonomics
- **Procreate-Style Vertical Brush Size & Opacity Thumb Sliders (`StylusSliderPod`):** Automatically docks beside the left tool capsule when **Pen** or **Eraser** is active, letting your non-dominant thumb glide stroke weight (`1–48px`) and opacity (`10–100%`) with a live circular preview bubble while the S Pen stays on the artboard.
- **Zen / Focus Canvas Mode (`Tab` or Top-Bar Fullscreen Toggle):** Smoothly slides and fades away all floating chrome islands, leaving 98%+ of the display dedicated to the canvas with a minimal corner `Play/Pause` + `Exit Focus` pill.
- **Wireframe / X-Ray Outline View Mode:** 1-tap toggle in the bottom-right Canvas HUD pill that renders all vector paths as crisp `1px` Electric Indigo (`#818CF8`) hairlines (selected paths in Coral-Rose `#FB7185`) with zero fills.
- **Touch-Modifier `LOCK` (`1:1` Constrain & `15°` Rotation Snap):** On-screen `Shift`-key equivalent in the Canvas HUD pill that locks squares/circles while drawing, constrains uniform aspect-ratio scaling, and snaps rotation handles to `15°` increments.
- **Eyedropper Sampling Loupe (`I`) & Auto Document Colors:** Dragging the Eyedropper tool displays a magnified floating color-ring loupe with live hex code (`#6366F1`), samples directly from hit-tested vector shapes, and pairs with an auto-extracted **Document Colors** swatch strip in `PropertiesPanel`.
- **Zoomed-In Floating Navigator Minimap (`CanvasNavigatorMinimap`):** Automatically appears at top-right when zoomed `>= 140%` with a miniature live artboard preview and draggable Electric Indigo viewport rectangle.
- **Live 120Hz Transform Readout HUD & Center-Anchored Zoom:** Displays live `JetBrainsMono` coordinates (`X · Y | W×H | Rotation°`) during drags with zero full-tree rebuilds; `+`, `-`, and `1:1` zoom anchor smoothly around the viewport center.
- **Infinite Design Streamline Stabilizer, Palm Rejection & Procreate Gestures:** Floating Pen stabilizer (`0%–95%`), background Isolate RDP curve fitting, S Pen inverted eraser / side-button erasing, 2-finger Undo, 3-finger Redo, and Two-Pane Smoked-Glass **Gestures & Shortcuts Field Guide** (`?`).

### 4. Visual Bento Inspector & Direct Vector Geometry
- **Grouped Bento Section Cards (`PropertiesPanel`):** Object Identity & `◆ Key` pose button, drag-to-scrub `ScrubbableNumberInput` capsules, **Document Colors** + 1-tap quick swatch strip, 2D HSV Color Studio (`ColorPickerDialog`), **Convert to Path**, **RDP Path Simplification**, **Flip X/Y**, and Z-order arrangement.
- **Direct Cubic Bezier Node Editing (`PathNodeEditHelper` & `SelectionOverlayPainter`):** `20px` touch-friendly hit targets, Periwinkle tangent arms, circular white/indigo anchor handles, and coral-rose control handles.
- **Screen-Space Coordinate Rulers (`CanvasRulersPainter`):** Toggleable top/left rulers with live selection span highlighting and dual-density artboard grid with center crosshairs.

### 5. Multi-Track Keyframe Animation & Split-Screen Export Studio
- **Linearity Move `Design | Animate` Workspace Switcher:** Smoothly collapses/expands the virtualized `TimelineView` (`ListView.builder(itemExtent: 30.0)` with isolated `playheadNotifier`) and toggles on-canvas motion trajectory paths & **Auto-Key**.
- **Slow-Mo / Fast-Forward Playback Speed Pill (`1×` / `0.5×` / `0.25×` / `2×`):** Inspect fast 120Hz motion in slow-motion directly from the Timeline transport cluster without altering project FPS or duration.
- **Direct-Draggable Cubic Bezier Easing Editor (`EasingPickerDialog`) & 3-Pass Onion Skinning.**
- **Universal Guided Tour Flag (`StudioTourService`):** Single persisted `hasCompletedGuidedTour` flag with dedicated replay buttons in the Dashboard and Editor.
- **Lottielab / Rive Split-Screen Export Studio (`ExportStudioDialog`):** Live animated preview stage (`Dark`, `Light`, `Checkerboard`) alongside a monospace code inspector for **Lottie JSON**, **Vector SVG 1.1**, and **High-Res PNG (1x/2x/4x)**.

---

## Architecture Overview

```mermaid
flowchart TD
    subgraph UI ["Presentation Layer (Flutter - 120Hz GlassPod Islands)"]
        SPLASH["SplashScreen (3.2s Boot Progress, Real Pre-Warming, Hero Morph)"]
        HOME["HomeScreen (Left Workspace Rail, Hero Row, Batch Select, Templates)"]
        SCREEN["EditorScreen (Full-Bleed Canvas, Focus Mode, StylusSliderPod)"]
        CANVAS["CanvasView (Stylus/Touch, Eyedropper Loupe, Minimap, Transform HUD)"]
        SIDEBAR["RightSidebar (Floating Smoked-Glass Inspector & Layers Pod)"]
        PROPS["PropertiesPanel (Bento Cards, Scrubbers, Document Colors)"]
        TIMELINE["TimelineView (Virtualized Dope-Sheet, Speed Pill, Easing Bar)"]
        EXPORT["ExportStudioDialog (Split-Screen Live Preview & Code Inspector)"]
        TOUR["InteractiveTutorialOverlay (6-Step Coach Pill)"]
    end

    subgraph State ["State, Isolates & Universal Services"]
        CTRL["EditorController (Tools, Outline/Constrain/Speed, O(1) Eval Cache)"]
        TOURSVC["StudioTourService (Single Universal hasCompletedGuidedTour Flag)"]
        ISOLATE["ComputeIsolateService (Background Curve Fit, JSON/Lottie/SVG Compile)"]
        FILES["FileStorageService (file_picker, PNG Supersampling, share_plus)"]
        DB["AppDatabase & AutoSaveService (Drift SQLite Draft Store)"]
    end

    subgraph Render ["Rendering Layer (Zero-saveLayer Vulkan Pipeline)"]
        DPAINTER["DocumentPainter (Scene Graph, Outline X-Ray, Onion Skin)"]
        OPAINTER["SelectionOverlayPainter (Screen-Space Gizmos, Motion Paths)"]
        RULERS["CanvasRulersPainter & InfiniteDotVoidPainter"]
        SPAINTER["ActiveStrokePainter (120Hz Live Stylus Inking Layer)"]
        ADAPT["render_adapters.dart (Expando<ui.Path> O(1) Native Path Cache)"]
    end

    subgraph Core ["Headless Core Engine (Pure Dart - Zero Flutter Imports)"]
        DOC["Document Model (GroupNode, RectNode, EllipseNode, PathNode, TextNode)"]
        CMD["Transactional Commands & Gesture-Merged Undo/Redo History"]
        ANIM["Single-Pass O(N) Animation Evaluator & Cubic Bezier Track Solvers"]
        GEO["Geometry (Vec2, Matrix2D, Bounds, Transform2D, PathData, PathEditHelper)"]
        IO["SVG 1.1 Parser/Exporter, Bodymovin LottieExporter & ProjectFormat JSON"]
    end

    SPLASH -->|"Preloaded Projects + Hero"| HOME
    HOME --> SCREEN
    HOME --> TOURSVC
    SCREEN --> CANVAS
    SCREEN --> SIDEBAR
    SCREEN --> TIMELINE
    SCREEN --> EXPORT
    SCREEN --> TOUR
    SIDEBAR --> PROPS
    TOUR --> TOURSVC

    CANVAS --> CTRL
    PROPS --> CTRL
    TIMELINE --> CTRL
    EXPORT --> ISOLATE

    CTRL --> CMD
    CTRL --> ANIM
    CTRL --> DPAINTER
    CTRL --> OPAINTER
    CTRL --> RULERS
    CTRL --> SPAINTER
    CTRL --> FILES
    CTRL --> DB

    DPAINTER --> ADAPT
    OPAINTER --> ADAPT
    ADAPT --> GEO
    CMD --> DOC
    ANIM --> DOC
    IO --> DOC
```

### Directory Structure

```text
lib/
├── config/
│   └── feature_flags.dart                   # Feature flags (enableCollaboration)
├── core/                                    # Pure Dart Headless Core (zero Flutter imports)
│   ├── animation/                           # Easing curves, tracks, single-pass O(N) evaluator
│   ├── collaboration/                       # CRDT document reconciler & peer presence models
│   ├── commands/                            # Reversible commands & gesture-merging History
│   ├── geometry/                            # Vec2, Matrix2D, Bounds, Transform2D, PathData, PathEditHelper
│   ├── io/                                  # SVG 1.1 I/O, LottieExporter, SampleProjectsCatalog
│   ├── model/                               # Document, Node hierarchy, RgbaColor, ShapeStyle
│   └── util/                                # Number formatting & SVG attribute parsers
├── render/
│   ├── canvas_rulers_painter.dart           # Screen-space coordinate rulers & infinite dot-matrix void
│   ├── document_painter.dart                # Scene graph painter (direct alpha, Outline X-Ray, onion skin)
│   ├── render_adapters.dart                 # Expando<ui.Path> O(1) native path cache & Paint adapters
│   ├── selection_overlay_painter.dart       # Screen-space selection gizmos, Bezier tangents, motion paths
│   └── stroke_renderer.dart                 # perfect_freehand outline generator & 120Hz live stroke painter
├── services/
│   ├── collaboration/                       # WebSocket collaboration client
│   ├── database/                            # Drift SQLite database & debounced AutoSaveService
│   ├── compute_isolate_service.dart         # Background Isolate worker pool (stroke fit, JSON/SVG/Lottie)
│   ├── file_storage_service.dart            # file_picker v13, clean PNG renderer, share_plus integration
│   └── studio_tour_service.dart             # Single universal Guided Tour flag (hasCompletedGuidedTour)
├── ui/
│   ├── theme/
│   │   └── studio_theme.dart                # Carbon Graphite + Indigo + Coral-Rose + Typography/Spacing tokens
│   ├── tutorial/
│   │   ├── interactive_tutorial_controller.dart # 6-step reactive guided tour state machine
│   │   └── interactive_tutorial_overlay.dart    # Floating smoked-glass coach pill
│   ├── widgets/
│   │   ├── canvas_navigator_minimap.dart    # Zoomed-in (>= 140%) draggable Navigator Minimap
│   │   ├── glass_pod.dart                   # 120Hz-safe Dark Smoked Glassmorphism container
│   │   ├── scrubbable_number_input.dart     # Drag-to-scrub numeric capsule with prefix pill badge
│   │   ├── studio_feedback.dart             # Floating smoked-glass StudioToast & StudioHaptics
│   │   ├── studio_icons.dart                # 32 custom pure-vector studio glyphs
│   │   ├── studio_loaders.dart              # StudioShimmer, StudioVectorSpinner & Skeletonizers
│   │   └── stylus_slider_pod.dart           # Procreate-style vertical Brush Size & Opacity thumb sliders
│   ├── canvas_view.dart                     # Full-bleed canvas, Eyedropper loupe, Transform HUD, Minimap
│   ├── color_picker_dialog.dart             # 2D HSV Color Studio square, hex input & swatches
│   ├── easing_picker_dialog.dart            # Direct-draggable P1/P2 cubic-bezier curve editor
│   ├── editor_controller.dart               # Central workspace, animation, speed & O(1) frame cache
│   ├── editor_screen.dart                   # Full-bleed workspace, Focus Mode & floating GlassPod islands
│   ├── editor_shortcuts.dart                # Keyboard shortcuts & intent actions (incl. Tab, I)
│   ├── export_studio_dialog.dart            # Split-screen live preview & code handoff modal
│   ├── home_screen.dart                     # Left Workspace Rail, Hero row, Batch Select & Templates Gallery
│   ├── layers_panel.dart                    # Reorderable rounded glass layer pill hierarchy
│   ├── onboarding_guide_dialog.dart         # Two-pane smoked-glass Gestures & Shortcuts Field Guide
│   ├── properties_panel.dart                # Visual Bento section cards, sliders & Document Colors
│   ├── right_sidebar.dart                   # Floating smoked-glass Inspector / Layers pod
│   ├── splash_screen.dart                   # 3.2s progress bar, pre-warming, Hero morph & Bezier orbit
│   ├── timeline_settings_dialog.dart        # Duration, FPS, loop & frame-snap configuration
│   ├── timeline_view.dart                   # Virtualized dope-sheet, Playback Speed pill & easing bar
│   └── transform_handles.dart               # Bounding box scale & rotation handle math
└── main.dart                                # App entrypoint with global crash protection
```

---

## Keyboard & Tablet Gesture Reference

| Input / Shortcut | Action |
|---|---|
| **Two-Finger Tap** or `Ctrl/Cmd + Z` | Undo last action (with haptic + floating glass toast) |
| **Three-Finger Tap** or `Ctrl/Cmd + Y` | Redo last action (with haptic + floating glass toast) |
| **Two-Finger Drag / Pinch** | Pan & focal-point zoom (`10% – 1000%`) |
| **S Pen Inverted Tip / Side Button** | Instant Vector Stroke Eraser |
| **Left Vertical Sliders (Pen/Eraser)** | Thumb-scrub Brush Size (`1–48px`) & Opacity (`10–100%`) |
| **Long-Press on Selected Object** | Floating Context Menu (Duplicate, Group, Z-Order, Delete) |
| **Long-Press Project Card (Dashboard)** | Enter Gallery Batch Multi-Select Mode |
| `Tab` (or Fullscreen Icon) | Toggle Zen / Focus Canvas Mode |
| `V` / `N` / `P` / `E` / `I` | Select (`V`), Node Edit (`N`), Pen (`P`), Eraser (`E`), Eyedropper (`I`) |
| `R` / `O` / `T` | Rectangle (`R`), Ellipse (`O`), Text (`T`) |
| `LOCK` Chip (Canvas HUD) | Constrain `1:1` squares/circles, uniform scale & `15°` rotation snaps |
| `Grid 4×4` Icon (Canvas HUD) | Toggle Wireframe / X-Ray Outline View Mode |
| `1×` Pill (Timeline Transport) | Cycle Playback Speed (`1×` / `0.5×` / `0.25×` / `2×`) |
| `Ctrl/Cmd + C` / `V` / `D` / `G` / `S` | Copy, Paste, Duplicate, Group, Save |
| `Delete` / `Backspace` | Delete selected element(s) |
| `Arrow Keys` (`+ Shift`) | Nudge selection by `1px` (`10px` with Shift) |

---

## Testing, Benchmarks & Quality Assurance

The codebase passes **`dart analyze --fatal-infos` with 0 issues** and includes **111 automated unit, widget, golden, and 120Hz performance stress tests**:

- **Core Geometry, Scene Graph & Serialization (`test/core/core_test.dart`):** Vec2, Matrix2D, Bounds, Transform2D pivot stability, PathData SVG `d` parsing, command coalescing, track interpolation, SVG 1.1 & `.svgb` round-tripping.
- **Competitor UX & Universal Guided Tour Flag (`test/core/intro_and_tutorial_test.dart`):** Verifies hollow stroke-only interior hit-testing, `SampleProjectsCatalog` templates, `StarPolygon`, `ConvertToPath`, `SimplifyPath`, `WorkspaceMode`, Rive `Auto-Key` with `0.0s` rest-pose pinning, all 6 steps of `InteractiveTutorialController`, and the single universal `StudioTourService.instance.hasCompletedGuidedTour` lifecycle.
- **120Hz Stress & Complex Vector Rig Benchmarks (`test/core/stress_benchmark_test.dart`):**
  - **250-Node / 1,250-Track 120Hz Playback:** Average total frame time = **`2.3–4.2 ms`** (`< 8.33 ms` 120Hz budget).
  - **120Hz Interactive Transform Drag + Smart Guides:** **`~0.11–0.18 ms / tick`** with `0` intermediate global widget rebuilds.
  - **Complex Vector Rig (6,054 Bezier Segments / Frame, 18,162 Painted / Frame with 3x Onion Skinning):** Average total 3-pass frame time = **`0.81–1.90 ms`**.
  - **120Hz Direct Bezier Node Editing (193 Handles + 128 Tangent Arms):** **`0.54 ms / tick`**.
- **UI & Widget Suite (`test/widget_test.dart`):** Verifies Splash → Home layout (zero overflow), all 32 custom `StudioIcon` glyphs, `ColorPickerDialog` & `EasingPickerDialog`, `StudioProjectGridSkeleton` & `StudioVectorSpinner`, `StudioToast` overlay pill, `StylusSliderPod`, `CanvasNavigatorMinimap`, `constrainProportions`, `extractDocumentColors()`, and `playbackSpeed`.

Run static analysis and the full test suite:
```powershell
dart analyze --fatal-infos ; flutter test --concurrency=2
```

---

## License

This project is licensed under the MIT License.

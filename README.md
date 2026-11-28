# SVG Builder (Pro Studio)

A professional, tablet-first vector graphics illustration and keyframe motion studio built with **Flutter**, engineered for **120Hz Android Tablets (API 29+) with S Pen / active stylus**.

SVG Builder bridges the gap between **Linearity Move / Curve** and **Rive / Lottielab** on Android tablets—combining 120Hz pressure-sensitive stylus inking, background Isolate curve fitting, direct cubic Bezier node editing, a multi-track keyframe dope-sheet with auto-keying and onion skinning, local-first SQLite persistence, and a split-screen interactive developer handoff studio (Bodymovin Lottie JSON, standalone SVG 1.1, high-res 1x/2x/4x PNG, and `.svgb` bundles).

---

## Key Features

### 1. Carbon Graphite + Smoked Glassmorphism Studio UI (`StudioTheme` & `GlassPod`)
- **Full-Bleed Infinite Canvas + Floating Island Pods:** The vector canvas fills 100% of the screen underneath floating smoked-glass islands (**Floating Top Studio Island Bar**, **Floating Left Stylus Tool Capsule**, **Floating Right Inspector Pod**, **Floating Bottom Timeline Dope-Sheet Pod**, and **Floating Canvas HUD Pills**).
- **Carbon Graphite + Electric Indigo + Coral-Rose Palette:**
  - **85% Carbon Graphite Neutral Foundation:** `#0B0C0E` canvas void, `#121317` panel surface, `#191B20` elevated tonal fill, and `#DE181A22` → `#CC111217` translucent smoked glass gradient with `1px` `#22FFFFFF` specular rims.
  - **12% Electric Indigo / Periwinkle (`#6366F1` / `#818CF8`):** Active tools, screen-space selection gizmos, cubic Bezier tangent arms, and on-canvas motion trajectory curves.
  - **3% Coral-Rose Focal Accent (`#F43F5E` / `#FB7185`):** Keyframe diamonds (`◆`), `● Auto-Key` recording indicator, Play button, and primary CTAs.
- **120Hz-Safe Adaptive Frosted Blur (`GlassPod`):** Renders optical `BackdropFilter` blur (`sigma: 14`) during normal editing and automatically switches to a zero-overhead translucent acrylic composite during active 120Hz stylus strokes or >80-node stress playback so framerate never drops.

### 2. Stylus-First & 120Hz Tablet Ergonomics (S Pen & Active Stylus)
- **Infinite Design Streamline Stabilizer Pill:** Floating top-left canvas HUD when the Pen tool is active, providing instant brush size (`1–64px`) and live EMA velocity smoothing (`0%–95%`).
- **Background Isolate Curve Fitting (`ComputeIsolateService`):** Offloads `perfect_freehand` outline generation and Ramer-Douglas-Peucker (RDP) curve simplification off the UI thread on stylus lift.
- **Pen-Only Mode & Palm Rejection:** Finger touches exclusively pan/zoom the viewport while the S Pen or active stylus draws. Toggleable in 1 tap from the left tool capsule.
- **Hardware Eraser & S Pen Side Button:** Physical inverted eraser tip (`PointerDeviceKind.invertedStylus`) and S Pen side buttons (`kPrimaryStylusButton`, `kSecondaryStylusButton`) activate real-time stroke erasing with unified undo history.
- **Procreate-Style Multi-Touch Gestures:** Two-finger tap for **Undo**, three-finger tap for **Redo**, and focal-anchored pinch-to-zoom (`10%` to `1000%`).

### 3. Visual Bento Inspector & Direct Vector Geometry
- **Grouped Bento Section Cards (`PropertiesPanel`):**
  - **Object Identity & Quick Key Pose:** Inline layer name editor paired with a 1-tap `◆ Key` pose button.
  - **Transform & Opacity:** Drag-to-scrub numeric capsules (`ScrubbableNumberInput` with tactile prefix pill badges for `X`, `Y`, `W`, `H`, `R`, `Op`) paired with touch/stylus visual sliders for **Opacity** and **Corner Radius**.
  - **Appearance & 1-Tap Quick Swatch Strip:** Fill & Stroke pickers, an inline 8-dot quick color swatch strip for instant 1-tap recoloring, visual **Stroke Width** slider, and segmented **Cap** (`Butt`, `Round`, `Square`) & **Join** (`Miter`, `Round`, `Bevel`) controls.
  - **Vector Ink Geometry & Depth Operations:** 1-tap **Convert to Path (`To Path`)** for procedural rectangles/ellipses, **RDP Path Simplification (`Simplify`)** with live anchor count badge, **Flip Horizontal (`Flip X`)**, **Flip Vertical (`Flip Y`)**, and Z-order arrangement tiles (`Front`, `Up`, `Down`, `Back`).
- **Direct Cubic Bezier Node Editing (`PathNodeEditHelper` & `SelectionOverlayPainter`):**
  - `20px` tablet touch-friendly hit targets for anchor vertices and cubic/quadratic control points, rendering Periwinkle tangent arms (`getControlTangents`) with square white/indigo anchor handles and circular coral-rose control handles.
- **Rounded Layer Pill Cards (`LayersPanel`):**
  - Reorderable hierarchical scene graph with rounded glass pill cards, color swatch dots, keyframe diamond indicators, visibility/lock toggles, and multi-selection grouping.

### 4. Multi-Track Keyframe Animation & Motion Engine
- **Linearity Move `Design | Animate` Workspace Switcher:**
  - Centered in the floating top island bar: **Design** mode collapses the timeline for maximum drawing area; **Animate** mode expands the floating multi-track dope-sheet, enables on-canvas motion trajectory curves, and activates **Auto-Key**.
- **SVGator On-Canvas Motion Trajectory Paths (`SelectionOverlayPainter`):**
  - Renders the selected object's curved spatial motion path across the artboard with 32 sub-frame easing velocity dots and timestamped Coral-Rose keyframe diamonds (`◆ 0.0s`, `◆ 1.5s`).
- **Rive `● Auto-Key` & Automatic `0.0s` Rest-Pose Pinning:**
  - Moving, rotating, scaling, or recoloring a node at `t > 0` automatically records a keyframe and pins the node's `0.0s` rest pose on that track's first keyframe in a single coalesced undo command.
- **Alight Motion 1-Tap Easing Preset Bar & Synchronized Virtualized Dope-Sheet (`TimelineView`):**
  - Virtualized `ListView.builder(itemExtent: 30.0)` track headers and keyframe lanes with isolated 120Hz playhead repaints.
  - Selecting any keyframe diamond (`◆`) reveals an inline 1-tap easing preset strip (`Linear`, `Ease Out`, `Ease In-Out`, `Bounce`, `Hold`, `Curve...`).
- **3-Pass Temporal Onion Skinning (`DocumentPainter`):**
  - Displays ghost silhouettes of previous frames (Coral-Rose tint) and upcoming frames (Electric Indigo tint).

### 5. Single Universal Guided Tour Flag (`StudioTourService`)
- **Universal Persisted State (`hasCompletedGuidedTour`):**
  - Managed by `StudioTourService.instance` (`lib/services/studio_tour_service.dart`) and persisted locally to `svg_builder_studio_settings.json`.
  - Automatically launches the 6-step interactive **Guided Animation Lab** coach overlay once for first-time users, and marks the universal flag `true` as soon as the user completes Step 6 or dismisses (`×`) the tour so subsequent project opens never auto-pop the tour.
- **Dedicated Replay Buttons:**
  - Users can retake the interactive tour anytime by clicking the dedicated **"Take Guided Tour"** / **"Replay Guided Tour"** button in the **Home Screen** header or **"Take Tour"** in the **Editor Top Studio Island Bar**.

### 6. Lottielab / Rive Split-Screen Export Studio (`ExportStudioDialog`)
- **Left Pane:** Live 60/120Hz interactive animation preview stage with Play/Pause, timeline scrubber, backdrop switcher (`Dark`, `Light`, `Transparency Grid`), and developer telemetry badges (`Payload KB`, `Layers`, `Frames`, `Bodymovin v5.7.8`).
- **Right Pane:** Format selector (`Lottie JSON` | `Vector SVG` | `High-Res PNG 1x/2x/4x`), live syntax-scrollable monospace code inspector, **1-Tap Copy Code**, **Share File**, and **Save to Device**.

---

## Architecture Overview

```mermaid
flowchart TD
    subgraph UI ["Presentation Layer (Flutter - 120Hz GlassPod Islands)"]
        SPLASH["SplashScreen & IntroEngineScreen (Live 120Hz Vector Choreography)"]
        HOME["HomeScreen (Template Shelf, Project Grid, Universal Tour Replay)"]
        SCREEN["EditorScreen (Full-Bleed Canvas + Floating Glass Islands)"]
        CANVAS["CanvasView (Stylus Listener, Stabilizer HUD, 120Hz Telemetry HUD)"]
        SIDEBAR["RightSidebar (Floating Smoked-Glass Inspector & Layers Pod)"]
        PROPS["PropertiesPanel (Bento Section Cards, Scrubbers, 1-Tap Swatches)"]
        TIMELINE["TimelineView (Virtualized Dope-Sheet, Auto-Key, Easing Bar)"]
        EXPORT["ExportStudioDialog (Split-Screen Live Preview & Code Inspector)"]
        TOUR["InteractiveTutorialOverlay (6-Step Coach Pill)"]
    end

    subgraph State ["State, Isolates & Universal Services"]
        CTRL["EditorController (Tool State, O(1) Eval Cache, Playhead Isolation)"]
        TOURSVC["StudioTourService (Single Universal hasCompletedGuidedTour Flag)"]
        ISOLATE["ComputeIsolateService (Background Curve Fit, JSON/Lottie/SVG Compile)"]
        FILES["FileStorageService (file_picker, PNG Supersampling, share_plus)"]
        DB["AppDatabase & AutoSaveService (Drift SQLite Draft Store)"]
    end

    subgraph Render ["Rendering Layer (Zero-saveLayer Vulkan Pipeline)"]
        DPAINTER["DocumentPainter (Scene Graph, Direct Alpha Modulation, Onion Skin)"]
        OPAINTER["SelectionOverlayPainter (Screen-Space Gizmos, Motion Trajectory Curves)"]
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

    SPLASH --> HOME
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
│   ├── document_painter.dart                # Scene graph painter (direct alpha modulation, onion skinning)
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
│   │   └── studio_theme.dart                # Carbon Graphite + Electric Indigo + Coral-Rose + Glass tokens
│   ├── tutorial/
│   │   ├── interactive_tutorial_controller.dart # 6-step reactive guided tour state machine
│   │   └── interactive_tutorial_overlay.dart    # Floating smoked-glass coach pill
│   ├── widgets/
│   │   ├── glass_pod.dart                   # 120Hz-safe Dark Smoked Glassmorphism container
│   │   └── scrubbable_number_input.dart     # Drag-to-scrub numeric capsule with prefix pill badge
│   ├── canvas_view.dart                     # Full-bleed canvas, stylus/touch gestures, floating HUD pills
│   ├── color_picker_dialog.dart             # HSV wheel, hex input & document palette picker
│   ├── easing_picker_dialog.dart            # Interactive 2D cubic-bezier curve editor
│   ├── editor_controller.dart               # Central workspace, animation & O(1) frame cache controller
│   ├── editor_screen.dart                   # Full-bleed canvas workspace with floating GlassPod islands
│   ├── editor_shortcuts.dart                # Keyboard shortcuts & intent actions
│   ├── export_studio_dialog.dart            # Split-screen live preview & code handoff modal
│   ├── home_screen.dart                     # Editorial project browser, template shelf & tour replay
│   ├── intro_engine_screen.dart             # Real-time 120Hz vector choreography showcase
│   ├── layers_panel.dart                    # Reorderable rounded glass layer pill hierarchy
│   ├── onboarding_guide_dialog.dart         # S Pen & multi-touch gesture guide dialog
│   ├── properties_panel.dart                # Visual Bento section cards, sliders & 1-tap swatches
│   ├── right_sidebar.dart                   # Floating smoked-glass Inspector / Layers pod
│   ├── splash_screen.dart                   # Animated stage-2 vector emblem & boot diagnostics
│   ├── timeline_settings_dialog.dart        # Duration, FPS, loop & frame-snap configuration
│   ├── timeline_view.dart                   # Virtualized multi-track dope-sheet & easing preset bar
│   └── transform_handles.dart               # Bounding box scale & rotation handle math
└── main.dart                                # App entrypoint with global crash protection
```

---

## Keyboard & Tablet Gesture Reference

| Input / Shortcut | Action |
|---|---|
| **Two-Finger Tap** or `Ctrl/Cmd + Z` | Undo last action |
| **Three-Finger Tap** or `Ctrl/Cmd + Y` | Redo last action |
| **Two-Finger Drag / Pinch** | Pan & focal-point zoom (`10% – 1000%`) |
| **S Pen Inverted Tip / Side Button** | Instant Vector Stroke Eraser |
| **Long-Press on Selected Object** | Floating Context Menu (Duplicate, Group, Z-Order, Delete) |
| **Horizontal Drag on `X/Y/W/H/R/Op` Pill** | 120Hz continuous numeric scrubbing |
| **Vertical Drag on Left Dock Color Orb** | Live brush size scrubbing (`1px – 64px`) |
| `V` / `A` / `P` / `E` | Select (`V`), Node Edit (`A`), Pen (`P`), Eraser (`E`) |
| `R` / `O` / `T` | Rectangle (`R`), Ellipse (`O`), Text (`T`) |
| `Ctrl/Cmd + C` / `X` / `V` / `D` | Copy, Cut, Paste (`+20px` offset), Duplicate |
| `Ctrl/Cmd + G` | Group selected elements |
| `Delete` / `Backspace` | Delete selected element(s) |
| `Arrow Keys` (`+ Shift`) | Nudge selection by `1px` (`10px` with Shift) |

---

## Testing, Benchmarks & Quality Assurance

The codebase passes **`dart analyze --fatal-infos` with 0 issues** and includes **106 automated unit, widget, golden, and 120Hz performance stress tests**:

- **Core Geometry, Scene Graph & Serialization (`test/core/core_test.dart`):** Vec2, Matrix2D, Bounds, Transform2D pivot stability, PathData SVG `d` parsing, command coalescing, track interpolation, SVG 1.1 & `.svgb` round-tripping.
- **Intro Engine, Competitor UX & Universal Guided Tour Flag (`test/core/intro_and_tutorial_test.dart`):**
  - Verifies hollow stroke-only interior hit-testing, `SampleProjectsCatalog` templates, `StarPolygon`, `ConvertToPath`, `SimplifyPath`, `WorkspaceMode`, Rive `Auto-Key` with `0.0s` rest-pose pinning, all 6 steps of `InteractiveTutorialController`, and the single universal `StudioTourService.instance.hasCompletedGuidedTour` lifecycle (first-time auto-start, completion/dismissal persistence, and dedicated button replay).
- **120Hz Stress & Complex Vector Rig Benchmarks (`test/core/stress_benchmark_test.dart`):**
  - **250-Node / 1,250-Track 120Hz Playback:** Average total frame time (Evaluation + Canvas Paint + Motion Trajectory Overlay) = **`2.31 ms`** (`< 8.33 ms` 120Hz budget, **433 FPS** theoretical headroom).
  - **120Hz Interactive Transform Drag + Smart Guides:** **`0.112 ms / tick`** with `0` intermediate global widget rebuilds.
  - **Spatial Hit-Testing & Full-Stage Marquee (250 Nodes):** **`1.01 ms`** per hit-test.
  - **500-Sample S Pen Curve Fitting & RDP Simplification:** **`8.10 ms`** total stroke fit latency (61% vertex reduction).
  - **Complex Vector Rig (6,054 Bezier Segments / Frame, 18,162 Painted / Frame with 3x Onion Skinning):** Average total 3-pass frame time = **`0.93 ms`** (`P95 = 2.07 ms`).
  - **120Hz Direct Bezier Node Editing (193 Handles + 128 Tangent Arms):** **`0.55 ms / tick`**.
  - **3-Level Nested Rig Auto-Key Drag & Lottie/SVG Compilation:** **`0.14 ms / tick`** drag latency; compiles `2.37 MB` Lottie JSON in `79 ms` and `163 KB` SVG 1.1 XML in `58 ms`.
- **Pro Studio Isolate & Audit Suite (`test/core/pro_studio_isolate_and_audit_test.dart`), Sprints S1–S6 (`test/core/sprint_s1_test.dart` .. `sprint_s6_test.dart`), Phase 6–8 (`phase6_7_test.dart`, `phase8_crdt_test.dart`), and Widget Smoke Tests (`test/widget_test.dart`).**

Run static analysis and the full test suite:
```powershell
dart analyze --fatal-infos ; flutter test
```

---

## License

This project is licensed under the MIT License.

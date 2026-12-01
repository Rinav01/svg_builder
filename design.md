# SVG Builder (Pro Studio) — UI/UX Design System & Screen Requirements (`design.md`)

**Target Hardware & Runtime Baseline:**
- **Primary Form Factor:** High-Resolution Android Tablets with Active Stylus / S Pen (`2560 × 1600` WQXGA, e.g., Lenovo Tab `TB336FU`, Samsung Galaxy Tab S-series, 120Hz Impeller Vulkan pipeline, Android API 29+).
- **Secondary Form Factors:** Desktop (Windows / macOS / Linux) with keyboard shortcuts and mouse wheel zoom, plus adaptive narrow/portrait tablet layouts (`< 860dp` / `< 960dp` width).
- **Theme Implementation:** [`lib/ui/theme/studio_theme.dart`](file:///d:/Flutter%20Projects/Personal/svg_builder/lib/ui/theme/studio_theme.dart) & [`lib/ui/widgets/glass_pod.dart`](file:///d:/Flutter%20Projects/Personal/svg_builder/lib/ui/widgets/glass_pod.dart)

---

## 1. Design Philosophy: Carbon Graphite + 120Hz-Safe Smoked Glassmorphism

SVG Builder uses an editorial **Carbon Graphite + Dark Smoked Glassmorphism** design language benchmarked against **Linearity Curve / Move**, **Procreate Dreams**, **Affinity Designer 2 iPad**, **Figma**, and **Rive**:

1. **Full-Bleed Infinite Canvas + Floating Island Pods (`GlassPod`):**
   - The dot-matrix vector canvas fills 100% of the viewport behind floating rounded smoked-glass islands with `1.0px` specular light-catching rims (`#22FFFFFF`).
   - **120Hz Adaptive Blur:** `GlassPod` uses optical `BackdropFilter` blur (`sigma: 14`) during normal editing and automatically switches to a zero-overhead translucent acrylic composite during active 120Hz stylus strokes or >80-node stress playback so frame pacing never drops.
2. **85 / 12 / 3 Color Hierarchy:**
   - **85% Carbon Graphite Neutral Foundation:** `#0B0C0E` infinite void, `#121317` studio surface, `#191B20` elevated fill, and `#DE181A22` → `#CC111217` smoked glass gradient.
   - **12% Electric Indigo / Periwinkle (`#6366F1` / `#818CF8`):** Active tools, selection gizmos, Bezier tangent arms, wireframe outlines, viewport navigator box, and motion trajectory curves.
   - **3% Coral-Rose Focal Accent (`#F43F5E` / `#FB7185`):** Keyframe diamonds (`◆`), `● Auto-Key` recording indicator, Play button, slow-mo playback speed badge, and primary CTAs.
3. **Offline Typography & Pure-Vector Iconography:**
   - **UI Sans (`Inter` variable font):** Bundled offline in `assets/fonts/Inter-Regular.ttf`.
   - **Technical Monospace (`JetBrainsMono` with `tabularFigures`):** Bundled offline for jitter-free 120Hz telemetry (`X`, `Y`, `W×H`, `ROT°`, `F18 / 180`, `0.60s`, `100%`, `#6366F1`).
   - **Custom Vector Glyphs (`StudioIcons`):** 32 pure-vector `CustomPainter` icons in [`lib/ui/widgets/studio_icons.dart`](file:///d:/Flutter%20Projects/Personal/svg_builder/lib/ui/widgets/studio_icons.dart).
4. **Tactile Feedback (`StudioToast` & `StudioHaptics`):**
   - Floating top-center `GlassPod` toasts (`lib/ui/widgets/studio_feedback.dart`) replace stock Material snackbars so notifications never obscure the Timeline dock, paired with `HapticFeedback` micro-ticks on gestures, tool switches, alignment, and keyframes.

---

## 2. Screen Flow & Architecture

```mermaid
flowchart TD
    NativeSplash["Stage 1: Native Android XML (#0B0C0E + Vector Emblem)"]
    FlutterSplash["Stage 2: SplashScreen (3.2s Progress Bar + Real DB/Isolate Pre-Warming)"]
    Home["HomeScreen (Left Workspace Rail, Hero Row, Batch Select, Templates)"]
    Editor["EditorScreen (Full-Bleed Canvas, Focus Mode, Sliders, Minimap, Timeline)"]

    NativeSplash --> FlutterSplash
    FlutterSplash -->|"Hero Brand Morph + Preloaded Projects"| Home
    Home -->|"Open / New / Template / Guided Lab"| Editor
```

---

## 3. Screen-by-Screen Requirements

### Screen 1: Pre-Warmed Animated Splash Screen ([`splash_screen.dart`](file:///d:/Flutter%20Projects/Personal/svg_builder/lib/ui/splash_screen.dart))
- Full-bleed infinite dot-matrix void (`InfiniteDotVoidPainter`) with radial Indigo/Coral ambient glow, top-left engine telemetry chip (`SVG BUILDER PRO · v2.0 · 120HZ IMPELLER`), orbiting Bezier node/diamond ring (`_SplashOrbitPainter`), and `Hero(tag: 'studio_brand_mark')` smoked-glass emblem plinth.
- 3.2-second glowing Indigo → Coral-Rose gradient progress bar with tabular percentage readout (`0% → 100%`), 4 boot stage messages, and a guarded `SKIP →` pill.
- Runs real async pre-warming (`StudioTourService`, Drift `AppDatabase.getAllProjects()`, and background Isolate `DocumentMetadataSummary` decoding) in parallel with boot, passing preloaded data directly to `HomeScreen` so the Dashboard opens instantaneously with zero redundant skeleton flash.

### Screen 2: Full-Viewport Tablet Dashboard ([`home_screen.dart`](file:///d:/Flutter%20Projects/Personal/svg_builder/lib/ui/home_screen.dart))
- **Left Floating Workspace Rail (`212dp` on `>= 960dp`, collapsing to top filter chips on `< 960dp`):**
  - `Hero(tag: 'studio_brand_mark')` brand identity, **Workspace Filters** with live counts (**All Files**, **Animated**, **Static Vectors**, full-grid **Templates** browser), **Quick Actions** (`Artboard Presets`, `Import .svg / .svgb`), and pinned **Guided Lab / Replay Tour** & **Gestures & Keys** card.
- **Editorial Hero Row (`Continue Working` + `Quick Start` 2×2 Bento):**
  - Left (`flex: 6`): Spotlights the most recent project with a large live vector stage preview, metadata, and `Continue Editing →` CTA (or Guided Lab Welcome Hero when empty).
  - Right (`flex: 4`): 1-tap `Tablet 4:3`, `Motion 16:9`, `Emblem 1:1`, and `Import File` bento tiles.
- **Recent Files Gallery & Batch Multi-Select:**
  - Adaptive 3-column gallery on tablets (`1.28` aspect ratio) with an integrated **`+ New Vector Canvas`** card, **Select** toggle / long-press **Batch Multi-Select Mode** (with floating smoked-glass `Select All`, `Duplicate`, `Delete`, `Done` bar), **Sort Pill** (`Recent`, `Name`, `Oldest`), **Grid / Compact List Toggle**, **GlassPod New Artboard Studio**, and a slim `34dp` bottom Studio Status footer.
- **Editorial Studio Templates Showcase:** `232×160dp` live vector showcase cards with category tags.

### Screen 3: Core Studio Editor Workspace ([`editor_screen.dart`](file:///d:/Flutter%20Projects/Personal/svg_builder/lib/ui/editor_screen.dart))
- **Floating Top Header Island:** Back, Document Title pill, Auto-Save status dot, centered `Design | Animate` mode switcher, Undo/Redo cluster, `Take Tour` pill, Export split pill, **Zen / Focus Mode** toggle (`Tab`), and **Inspector** toggle.
- **Floating Left Tool Capsule & Procreate-Style Vertical Sliders:**
  - Tools: `Select (V)`, `Node Edit (N)`, `Pen (P)`, `Eraser (E)`, `Rect (R)`, `Ellipse (O)`, `Star`, `Text (T)`, `Eyedropper (I)`, plus Palm-Rejection toggle and Color Orb.
  - **`StylusSliderPod` (`lib/ui/widgets/stylus_slider_pod.dart`):** Automatically slides in beside the left rail when `Pen` or `Eraser` is active for thumb-scrubbing Brush Size (`1–48px`) and Opacity (`10–100%`) with a live circular preview bubble.
- **Full-Bleed Vector Canvas & HUDs ([`canvas_view.dart`](file:///d:/Flutter%20Projects/Personal/svg_builder/lib/ui/canvas_view.dart)):**
  - Screen-space coordinate rulers (`CanvasRulersPainter`), live 120Hz **Transform Readout HUD** (`X · Y | W×H | Rotation°`), **Eyedropper Color-Sampling Loupe**, zoomed-in **Navigator Minimap** (`>= 140%`, `canvas_navigator_minimap.dart`), floating Contextual Selection Bar, and bottom-right HUD pill (`Zoom %`, `FIT`, `1:1`, `-`, `+`, **Outline X-Ray**, **`LOCK` 1:1 Constrain**, `MULTI`).
- **Floating Right Inspector Pod (`RightSidebar`, `PropertiesPanel`, `LayersPanel`):**
  - Smooth `AnimatedSlide` + `AnimatedOpacity` transitions, collapsible Bento section cards, `ScrubbableNumberInput`, auto-extracted **Document Colors** + quick swatch strip, and Material-backed `ExpansionTile` layer cards.
- **Floating Bottom Timeline Dope-Sheet (`TimelineView`):**
  - Smooth `AnimatedContainer` collapse/expand (`48dp` ↔ `220dp`), virtualized `ListView.builder(itemExtent: 30.0)`, isolated 120Hz `playheadNotifier`, **Playback Speed Pill** (`1×` / `0.5×` / `0.25×` / `2×`), `Auto-Key`, `+ Pose`, Onion Skinning, and inline Easing Preset bar.
- **Two-Pane Gestures & Shortcuts Field Guide (`OnboardingGuideDialog`):**
  - `740×492dp` responsive `GlassPod` modal with 4 category tabs (`S Pen & Stylus`, `Touch Gestures`, `Canvas & Motion`, `Keyboard`) and monospace gesture/keycap cards.

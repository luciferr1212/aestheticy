# UI Foundation Architecture & Design System Documentation

## Overview

Phase 3a establishes the design system, theme tokens, glass rendering system, settings store, localization foundation, and developer Design Gallery for Aestheticy.

---

## 1. Directory Structure

```text
lib/ui/
├── artist_names/
│   ├── artist_name_scope.dart        # Inherited notifier exposing ArtistNameStore
│   └── artist_name_store.dart        # User translations store & display resolver
├── audio_panels/
│   ├── audio_panels_view.dart        # Combined side-by-side / stacked EQ & Signal Path
│   ├── eq_controller.dart            # Equalizer controller with 50ms trailing engine throttle
│   ├── eq_scope.dart                 # Inherited notifier exposing EqController
│   ├── eq_store.dart                 # eq_settings.json persistence with built-in presets
│   └── signal_path_model.dart        # Pure 4-stage pipeline builder and text export
├── gallery/
│   ├── design_gallery_screen.dart    # Full-screen developer gallery (Ctrl+Shift+G)
│   └── performance_metrics.dart      # Pure calculations for frame timings & export
├── home/
│   ├── home_controller.dart          # Home ChangeNotifier with daily rotation & SWR cache
│   ├── home_greeting.dart            # Pure time-of-day localized greeting helper
│   ├── home_models.dart              # Home hero, resume session, and rotating row models
│   ├── home_view.dart                # Calm 3-element Home screen (EN/AR RTL)
│   └── widgets/
│       ├── home_hero_card.dart       # Now Playing / Resume last session / calm idle hero
│       └── home_media_row.dart       # Lazy horizontal album/track shelves (CoverCache)
├── intro/
│   ├── hershey_script_font.dart      # Generated Hershey Script Simplex single-stroke data (read-only)
│   ├── hershey_text_layout.dart      # Pure-Dart stroke layout & uniform Catmull-Rom smoothing
│   ├── intro_layout.dart             # Pure-Dart hero/welcome/user layout math (LTR + RTL mirror)
│   ├── intro_overlay.dart            # Once-per-launch intro overlay (pen + ShaderMask fallback)
│   ├── intro_pen_painter.dart        # CustomPainter stroking cached paths with pen tip (no blur)
│   ├── intro_pen_path.dart           # Cached ui.Path & PathMetric builder with pen-lift pauses
│   ├── intro_texts.dart              # Hero/budget constants and 24-char user line resolver
│   └── intro_timeline.dart           # Pure-Dart 3.8s normal & 1.6s reduceMotion timelines
├── glass/
│   ├── glass_blur_budget.dart        # Global budget enforcer (max 6 concurrent blurs)
│   ├── glass_button.dart             # GlassIconButton & GlassPillButton
│   ├── glass_quality.dart            # Quality tiers: full (flagship default), light, off
│   ├── glass_scope.dart              # Inherited notifier exposing GlassController
│   └── glass_surface.dart            # Adaptive surface widget (BackdropFilter in full)
├── l10n/
│   ├── app_strings.dart              # Pure Dart EN & AR dictionary & textDirectionFor()
│   ├── locale_controller.dart        # Ambient Locale & TextDirection coordinator
│   └── number_format.dart            # Digit localizer, duration and count formatting
├── now_playing/
│   ├── cover_palette.dart            # 12-hue bin palette extractor with LRU caching
│   ├── full_screen_view.dart         # Immersive window fill with ambient canvas blobs
│   └── now_playing_view.dart         # Desktop two-column player with isolated seekbar
├── quick_search/
│   └── quick_search_overlay.dart     # Global floating Ctrl+K overlay with section caps
├── settings/
│   ├── app_settings.dart             # Immutable settings model with tolerant parser
│   ├── app_shortcuts.dart            # Single source of truth for keyboard shortcuts
│   ├── audio_settings_applier.dart   # Audio settings applier with typed error enum
│   ├── settings_scope.dart           # Inherited notifier exposing SettingsStore
│   ├── settings_store.dart           # Debounced atomic JSON persistence
│   └── settings_view.dart            # Central configuration screen (max 1 blur surface)
│   ├── shell/
│   │   ├── app_navigator.dart            # Pure Dart hierarchical navigation controller
│   │   └── app_shell.dart                # Desktop application shell with adaptive glass
│   ├── stats/
│   │   ├── stats_controller.dart         # Stats ChangeNotifier (local ranges, deltas, SWR)
│   │   ├── stats_date_range.dart         # DST-safe local calendar windows (EN Mon / AR Sat)
│   │   ├── stats_formatters.dart         # Localized hours/minutes, dates & arabicNumerals
│   │   ├── stats_models.dart             # Immutable bar, busiest-day, and snapshot models
│   │   ├── stats_view.dart               # Calm Stats screen (EN/AR RTL, ErrorPresenter retry)
│   │   └── widgets/
│   │       ├── stats_activity_heatmap.dart # 7x24 CustomPainter heat strip with hover/focus
│   │       ├── stats_bar_chart.dart      # CustomPainter daily/monthly bars with hover/focus
│   │       ├── stats_ranked_lists.dart   # Top 10 tracks/artists/albums (CoverCache + actions)
│   │       └── stats_summary_grid.dart   # 4 calm KPI tiles (time, plays, new, busiest day)
│   ├── wrapped/
│   │   ├── wrapped_card_pages.dart       # 8 matte Wrapped / Weekly recap cards
│   │   ├── wrapped_controller.dart       # Monthly/weekly coordinator reusing StatsDateRange
│   │   ├── wrapped_poster_renderer.dart  # Offscreen 1080x1350 PNG poster renderer & safe export
│   │   └── wrapped_view.dart             # Paged card viewer, keyboard/RTL nav & month selector
│   └── theme/
    ├── app_colors.dart               # Static WCAG-compliant color palette
    ├── app_spacing.dart              # Standard spacing and border radii
    ├── app_theme.dart                # Material 3 dark theme builder
    ├── app_typography.dart           # Windows desktop font family & text scale
    └── font_manager.dart             # Runtime FontManifest parser with system fallback
```

---

## 2. Design Tokens Table

### Colors & WCAG Contrast Compliance

All colors were verified against WCAG 2.1 relative luminance standards:

| Token | Value | Opacity / Role | Measured Contrast on Base | WCAG Compliance |
|---|---|---|---|---|
| `base` | `#0F1115` | 100% background | — | Base target |
| `surface` | `#1D1C25` | 100% elevated card surface | 1.15:1 | Non-text container |
| `text` | `#E9E7F0` | Primary high-contrast text | 15.4:1 | AAA (>= 7.0:1) |
| `textSecondary` | `#A9A7B3` | Secondary metadata text | 7.8:1 | AA (>= 4.5:1) |
| `textMuted` | `#8E8C99` | Captions & inactive labels | 5.6:1 | AA (>= 3.0:1) |
| `accent` | `#D3C9EA` | Lavender highlight & controls | 12.3:1 | AA (>= 4.5:1) |
| `accentSoft` | `#C9BEE4` | Soft secondary accent | 11.2:1 | AA (>= 4.5:1) |
| `accentFill` | `Color(0x42D3C9EA)` | 26% alpha accent fill | — | Translucent fill |
| `border` | `Color(0x1FFFFFFF)` | 12% alpha white border | — | Surface boundary |
| `borderSubtle` | `Color(0x14FFFFFF)` | 8% alpha white border | — | Inactive boundary |
| `fillGlass` | `Color(0x0CFFFFFF)` | 4.5% alpha white fill | — | Full-tier glass |
| `fillControl` | `Color(0x12FFFFFF)` | 7% alpha white fill | — | Glass control buttons |
| `danger` | `#D9908F` | Soft muted coral | 7.2:1 | AA (>= 4.5:1) |
| `success` | `#A9C4AE` | Soft muted sage | 9.4:1 | AA (>= 4.5:1) |

### Spacing & Corner Radii

- **Spacing:** `s4` (4 dp), `s8` (8 dp), `s12` (12 dp), `s16` (16 dp), `s24` (24 dp), `s32` (32 dp).
- **Radii:** `r10` (10 dp), `r12` (12 dp), `r16` (16 dp), `r22` (22 dp - default glass surface), `r26` (26 dp), `pill` (999 dp).

### Typography Scale

- **Font Family:** `'Segoe UI Variable'`, `'Segoe UI'`.
- **Font Fallback:** `['Segoe UI', 'Tahoma', 'Arial']` (renders Arabic seamlessly without external font downloads).
- **Display:** 32.0 dp / w600 / height 1.25.
- **Title:** 20.0 dp / w600 / height 1.30.
- **Body:** 14.0 dp / w400 / height 1.43.
- **BodyStrong:** 14.0 dp / w600 / height 1.43.
- **Caption:** 12.5 dp / w400 / height 1.36.
- **Micro:** 11.0 dp / w500 / letterSpacing 0.8 / height 1.36 (for uppercase labels).

---

## 3. Glass System & Blur Budget

The glass system prioritizes a flagship-first design with optional fallbacks across three quality tiers:

1. **`full` (Flagship Default):**
   - Composes a 1.5x saturation boost with Gaussian blur: `ImageFilter.compose(outer: ColorFilter.matrix(saturation 1.5), inner: ImageFilter.blur(sigmaX: 30, sigmaY: 30))`.
   - 4.5% alpha translucent fill with 1px 12% white border and a subtle top inner highlight.
   - Enforces the **Glass Blur Budget** (`kMaxBlurredSurfaces = 6`): `GlassBlurBudget.instance.tryAcquire(this)`. At most **6** blurred surfaces may be active concurrently across the entire app.
   - If budget acquisition fails (e.g. 7th surface mounted), it gracefully falls back to `light` rendering (never blur a 7th surface).
2. **`light` (Performance Fallback):**
   - Zero `BackdropFilter` and zero GPU blur overhead.
   - Opaque vertical simulated gradient: `rgba(52, 50, 62, 0.84)` to `rgba(32, 31, 40, 0.88)`.
   - 1px 10% white border and soft drop shadow (blur 28, offset y 10, black 28% alpha).
3. **`off` (Maximum Compatibility):**
   - Solid flat `AppColors.surface`, 1px subtle border, zero drop shadow.

Every surface is wrapped in a `RepaintBoundary` to isolate paint invalidation. Translucency is strictly prohibited without real blur; only `full` is translucent.

---

## 4. Glass Control Buttons

Two standard button widgets sit on top of glass surfaces (`GlassIconButton` and `GlassPillButton`):
- **Never invoke blur:** They never use `BackdropFilter` and never request `GlassBlurBudget`.
- **Standard look:** 7% alpha white fill (`AppColors.fillControl`) and 1px 12% alpha border (`AppColors.border`).
- **Interactive states:**
  - Hover: +4% alpha fill (100ms fade).
  - Pressed: -2% alpha fill.
  - Focus: 2px solid accent ring (accessible via Tab and Enter/Space keyboard navigation).
  - Disabled: 40% overall opacity with no hover or press effects.
- **Variants:**
  - `normal`: standard translucent control.
  - `primary`: strictly reserved for Play/Pause transport. 26% alpha accent fill (`AppColors.accentFill`), 45% alpha accent border.
  - `selected`: toggle state (e.g. active shuffle/repeat), accent fill with accent icon.
- **GlassQuality off:** Renders with a solid 6% lightened surface fill (`#282733`) and zero transparency.
- **Accessibility:** `tooltip` and `semanticLabel` are mandatory parameters on every icon button.

---

## 5. Settings Model & Persistence

- **Model:** Immutable `AppSettings` with value equality, `copyWith`, `toJson`, and tolerant `fromJson`.
- **Keys & Defaults:**
  - `language`: `'en'` (`'en'` or `'ar'`).
  - `userName`: `''`.
  - `glassQuality`: `GlassQuality.full` (`'full'`, `'light'`, or `'off'`).
  - `reduceMotion`: `false`.
  - `sidebarCompact`: `false`.
  - `libraryViewMode`: `'square'` (`'square'`, `'wide'`, or `'list'`).
  - `albumSort`: `'recentlyAdded'`.
  - `trackSort`: `'title'`.
- **Storage Location:** `ui_settings.json` located in `getApplicationSupportDirectory()/Aestheticy/` (reusing the same directory path strategy as `SqliteLibraryRepository`).
- **Atomic & Debounced:** Writes are debounced by 400ms, written to `ui_settings.json.tmp`, and atomically renamed.
- **Resilience:** If the file is missing or corrupted, defaults are loaded and the corrupted file is renamed to `ui_settings.json.bad`. Writes never crash or throw to the UI.
- **Single Source of Truth:** `SettingsStore.bindGlassController(...)` synchronizes `GlassController` with persistent settings.

---

## 6. Localization & RTL Rules

- Pure Dart static lookup (`AppStrings.t(key, language: ...)`), no external packages or code generation.
- Complete 1:1 parity between English (`en`) and Modern Standard Arabic (`ar`).
- **Layout Rules:**
  - Always use `EdgeInsetsDirectional`, `AlignmentDirectional`, `BorderRadiusDirectional`, `PositionedDirectional`, and `TextAlign.start`/`end`. Never hardcode left or right.
  - Directional navigation icons (e.g. chevrons, back arrows) flip in RTL; non-directional icons (e.g. play, search, volume) never flip.
  - Media transport controls and seek bars are explicitly wrapped in `Directionality(textDirection: TextDirection.ltr)` to preserve left-to-right temporal progression across all languages.
  - Audio file metadata (track titles, artist names, album titles) is NEVER translated. It is rendered with its own intrinsic direction computed via `textDirectionFor(String)` by inspecting the first strong directional character.
  - Numbers and durations remain in standard Western digits (e.g. `1:24`).

---

## 7. Design Gallery

- **Shortcut:** Press `Ctrl + Shift + G` anywhere in the app to open the Design Gallery.
- **Availability:** Active across **ALL** build modes (Debug, Profile, and Release).
- **Dismissal:** Press `Esc` or the close icon in the app bar.
- **Features:**
  1. Color palette and typography token samples.
  2. Live `GlassSurface` specimens (Full, Light, Off) with an interactive quality switcher.
  3. All button variants (Normal, Primary, Selected, Disabled) across Small (32dp), Medium (40dp), and Large (56dp).
  4. Language switcher (English / Arabic) with bidirectional sample text rendered using `textDirectionFor()`.
  5. Reduce motion toggle.
  6. **Performance Panel:** Captures frame timings via `SchedulerBinding.instance.addTimingsCallback` across a rolling 300-frame window. Displays average and p95 build/raster times, percent of slow frames (> 16.7ms), quality tier, and build mode. Includes "Reset" and "Copy results" buttons.
  7. **Animate Test Toggle:** Runs a worst-case continuous moving blob under glass surfaces for benchmarking. Automatically forced off when `reduceMotion` is active.

---

## 8. App Shell Structure & Navigation

### Shell Layout (`lib/ui/shell/`)
The desktop shell orchestrates five core architectural components:
1. **Ambient Background (`AmbientBackground`):** Static calm background painted with a single `CustomPainter` inside a dedicated `RepaintBoundary`. Combines base `#0F1115` with two soft radial gradients: muted purple `#6B5B7B` (45% alpha) and muted teal `#3F6C7A` (30% alpha) anchored at opposite corners.
2. **Sidebar Navigation (`Sidebar`):** `GlassSurface` (blur slot 1). Expands to 208 dp and compacts to 64 dp with a 150ms animation (instant when `reduceMotion` is true). Compact state is persisted in `AppSettings.sidebarCompact`. Contains:
   - Brand Header: "Aestheticy" with "by mido" credit.
   - Section "Library": Albums, Artists, Tracks.
   - Section "Yours": Playlists, Favorites, Recently played (disabled placeholders with "Soon" label).
   - Section "Tools": Audio Lab (enabled, direct access to `AudioLabScreen`), Last.fm (disabled placeholder with "Soon" label, neutral icon, no external links).
   - Bottom items: Folders (triggers folder management sheet) and Settings (disabled placeholder with "Soon" label).
3. **Dynamic Content Area:** Switches between destinations without blur overhead or unnecessary rebuilds (120ms fade, instant when `reduceMotion` is true).
4. **Scanning Progress Panel (`ScanningPanel`):** Floats at the top of content when `ScanService.isScanning` is true, displaying current phase, file counts, and an active Cancel button.
5. **Bottom Now-Playing Bar (`BottomNowPlayingBar`):** Floating `GlassSurface` (blur slot 2, height 84 dp, radius 24 dp) anchored with 16 dp margins. Features:
   - Start side: Cover thumbnail (52x52, radius 10), track title, artist name, directional expand chevron; whole area taps to stub SnackBar ("Soon").
   - Center side: Directionality forced to LTR; previous, primary play/pause, next buttons, and an isolated seekbar with time labels. Seek position updates rebuild only the seek slider leaf.
   - End side: Volume button (opens Glass popup with volume slider), lyrics (disabled), queue (disabled), equalizer (disabled), full screen (disabled).
6. **Docked Side Panel (`SidePanel`, `SidePanelController`):** Responsive Queue/Lyrics panel anchored on the end side with no drag-resize handle. Width scales cleanly as `SidePanelController.panelWidthFor(windowWidth) = (windowWidth * 0.22).clamp(280.0, 320.0)` (`280 px` at `1000 px`, `281.6 px` at `1280 px`, `320 px` at `1600 px`+), auto-hides cleanly below `kAutoHideWidthThreshold` (`1000 px`) without mutating saved state, and lays out cleanly across `en`/`ar` (LTR/RTL) and `Large` text scale (`1.10x`).

### Navigation Model (`AppNavigator`)
Pure Dart `ChangeNotifier` managing `AppDestination`:
`albums`, `artists`, `tracks`, `albumDetail`, `artistDetail`, `audioLab`, `folders`.
Detail screens retain selected entity IDs and support back navigation returning cleanly to previous list states.

---

## 9. Library Screens (`lib/ui/library/`)

All library screens consume the existing `LibraryRepository` and `ScanService` interfaces directly without mocking or fake datasets:
1. **Welcome View (`WelcomeView`):** Displayed when library folders are empty. Greets the user, provides an optional name field (shown only when `userName` is empty; trimmed and clamped to 40 characters), and an "Add folder" button to initiate library scanning.
2. **Library Header (`LibraryHeader`):** Common header for list views featuring dynamic greeting (calculated from `greetingKey(DateTime.now())`), display title, debounced search field (250ms debounce with Ctrl+K chip hint), item count badge, sort dropdown chip (persisted to settings), and view mode toggle on Albums view.
3. **Albums View (`AlbumsView`):** Virtualized grid supporting `square` (cover tile with metadata below), `wide` (horizontal card with cover on start side), and `list` (compact table row). Retrieves decoded artwork from `CoverCache` and falls back to a calm gradient placeholder. Tapping an album navigates to `AlbumDetailView`.
4. **Artists View (`ArtistsView`):** Virtualized grid of circular avatars with deterministic calm gradients derived from artist name hash. Displays merged badges for aliases and provides a context menu with "Merge into…", "Artist rules...", and disabled "Choose picture" stubs. Tapping an artist navigates to `ArtistDetailView`.
5. **Tracks View (`TracksView`):** Virtualized fixed-height table rendering track title, artist, album, and duration. Currently playing track is highlighted with accent tint and animated 3-bar equalizer (static when paused or `reduceMotion` is true). Double-clicking starts playback from that track.
6. **Album Detail (`AlbumDetailView`):** Large 220 dp artwork, album title, artist, release year, track count, primary Play and normal Shuffle buttons, and full album tracklist.
7. **Artist Detail (`ArtistDetailView`):** Large circular avatar, artist name, track count, Play and Shuffle actions, back button, and complete artist tracklist.

---

## 10. Decisions

- **D1:** All color tokens met or exceeded WCAG AAA and AA contrast ratios on `#0F1115` without requiring adjustments (`text` at 15.4:1, `textSecondary` at 7.8:1, `textMuted` at 5.6:1, `accent` at 12.3:1).
- **D2:** `GlassController` binds to `SettingsStore` as the single source of truth, guaranteeing consistent quality across app restarts.
- **D3:** `AppSettings.fromJson` validates string tokens against known sets and strictly falls back to field defaults on invalid values while ignoring unexpected keys.
- **D4:** Responsive `Wrap` layouts are used in `DesignGalleryScreen` to guarantee zero `RenderFlex` overflows on compact test or split viewports.
- **D5:** `textDirectionFor()` ignores whitespace, punctuation, brackets, and digits to determine direction strictly from the first strong character.
- **D6:** Flagship-first default: moved default glass quality to `GlassQuality.full` everywhere with saturation 1.5 boost composed with 30px blur, and expanded `GlassBlurBudget` capacity from 2 to 6 (`kMaxBlurredSurfaces = 6`). Beyond 6, surfaces fall back to `light`.
- **D7:** Pure Dart navigation model with `AppNavigator` avoids heavy router dependencies and supports seamless back navigation from detail views to list screens.
- **D8:** Overlay `Directionality` moved to `MaterialApp.builder` wrapping the root `Navigator`, ensuring tooltips, popup menus, dialogs, and snackbars automatically inherit RTL layout in Arabic.
- **D9:** Leaf-level stream listeners (`ValueListenableBuilder`/`StreamBuilder`) for player seekbar isolate position ticks, ensuring 0 rebuilds for metadata and the parent now-playing bar.
- **D10:** Disabled placeholders for upcoming features (Last.fm, Playlists, Favorites, Recently Played, Equalizer, Queue, Lyrics) retain accessible tooltips and 40% muted opacity without invoking external web browsers, processes, or network requests.
- **D11:** First launch onboarding (`WelcomeView`) shows username entry only when `userName` is empty in settings, clamping to 40 characters and immediately updating the top greeting.
- **D12:** `CoverPalette` extracts primary, secondary, and tertiary tones from album artwork using 12 hue bins (30° each). Target saturation is clamped to `<= 0.54` (ensuring 8-bit quantization never exceeds 0.55) and lightness is bounded between `0.25` and `0.60`. Multi-color extraction is cached in a 32-entry LRU cache, with deterministic hue shift derivation when fewer than 3 valid bins exist.
- **D13:** `GlassDensity.clear` provides a lighter glass surface variant with 22px blur and 0.08 tint in `full` mode (0.45 alpha in `light` mode), ideal for floating decorative elements and HUD overlays while respecting blur budget limits.
- **D14:** Ambient blob animation in `FullScreenView` runs on a single CustomPainter inside a dedicated `RepaintBoundary` capped to ~30 fps (`elapsed - lastTick >= 33ms`). The ticker automatically stops when `reduceMotion` is true or when app lifecycle enters `inactive`/`paused`, resuming on `resumed`.
- **D15:** `AppStrings.t` supports parameterized interpolation `{arg}` with fallback to the placeholder tag if an argument is omitted, verified by a strict source-code scanner test preventing unlocalized strings in `lib/ui/`.
- **D16:** Full-screen mode is implemented as an immersive in-app window fill that replaces the shell layout (releasing bottom bar blur budget slots) rather than an OS-level window resize or maximize. Back navigation and `Esc` return cleanly to the previous destination (`nowPlaying` or previous library view).

---

## 11. Now Playing & Full Screen Architecture (`lib/ui/now_playing/`)

### Now Playing View (`NowPlayingView`)
- **Layout:** Desktop two-column layout:
  - Start column (flex 5): Large 360dp album artwork with soft drop shadow, radial ambient glow matching extracted cover palette, track title and artist with directional text handling, isolated ticking seekbar, strictly LTR transport controls row (shuffle, previous, play/pause, next, repeat mode with '1' badge when `RepeatMode.one`), and volume slider.
  - End column (flex 5): Glass card containing Up Next queue with clickable tracks, "Clear upcoming" button, audio stream info pill (`AudioStreamInfo` container, codec, sample rate, bit depth, channels, bitrate, and lossless badge), and lyrics placeholder tab.
- **Top Controls:** Back navigation button and full-screen button (`AppDestination.fullScreen`).

### Full Screen View (`FullScreenView`)
- **Immersive Window Fill:** Completely fills the application window; hides sidebar and bottom bar, freeing blur budget slots.
- **Ambient Animated Blobs:** 3 large drifting color blobs driven by extracted `CoverPalette` and painted by `_BlobPainter` with smooth `RadialGradient` falloff without per-frame `MaskFilter`. Throttled to ~30 fps and observed by `WidgetsBindingObserver` to pause when minimized or out of focus.
- **Floating Glass Shapes:** 2 clear decorative `GlassSurface` panels (2 blur slots) drifting across the background, toggled on/off via top bar button and persisted in `AppSettings.fullScreenGlassShapes`.
- **Slender Progress Line:** 2dp high progress line spanning the entire bottom edge with hover time labels.
- **Auto-Fading Top Controls:** Top bar with "by mido" credit, glass shapes toggle, and exit button fades out after 3 seconds of mouse inactivity, reappearing on mouse motion. Keyboard navigation supports `Space` (toggle play/pause), `ArrowLeft`/`ArrowRight` (seek -5s/+5s), and `Esc` (exit to previous view).

---

## 12. Settings Screen & System Controls (`lib/ui/settings/`)

### Settings View (`SettingsView`)
- **Navigation:** Accessible from the sidebar Settings tile; `Esc` or the back icon button navigates back to the previous list view (`AppNavigator.goBack()`).
- **Layout & Blur Budget:** Scrollable page with max width 880dp centered horizontally. Exactly **one** `GlassSurface` blurred container is used for the entire card (`density: regular`), while all interior section cards are plain translucent containers (`AppColors.fillGlass`, zero blur), strictly respecting the concurrent 6-surface blur budget.
- **Sections (in order):**
  1. **Language and Profile:** Live interface language toggle (English / العربية) flipping directionality and strings instantly; Arabic numerals toggle (enabled strictly when Arabic is selected); User display name text field (trimmed, clamped to 40 characters).
  2. **Appearance:** Glass quality segmented selector (Full / Light / Off) with explanatory captions; Reduce motion switch; "Glass shapes in full screen" toggle; Text size segmented selector (Small 0.92x / Normal 1.0x / Large 1.10x).
  3. **Fonts:** Font picker reading registered families dynamically from `FontManifest.json` at runtime via `FontManager`. Shows "System default" (`Segoe UI Variable` stack) and registered families. Includes live preview specimen `Golden Hour · فيروز · 1:24`.
  4. **Artist Names:** Display name mode selector: `asTagged` (raw tag strings), `followLanguage` (Arabic replacement if Arabic interface, raw otherwise), or `alwaysArabic` (uses Arabic replacement if known). Includes list of custom mappings with add/edit dialog, diacritic/case-insensitive exact whole-name matching, and delete actions.
  5. **Audio:** Output device dropdown populated from `engine.devices` with refresh button; Exclusive mode toggle (disabled with helpful explanation when `engine.capabilities.exclusiveMode` is false); ReplayGain mode segmented selector (Off / Track / Album); ReplayGain preamp slider (-15 to +15 dB, clamped, displaying dB value); Crossfade row disabled with "Soon" badge. All audio adjustments go through `AudioSettingsApplier` and surface localized inline errors on failure.
  6. **Library:** Music folders row with "Manage" button navigating to the folder manager; live read-only folder count and track count badges.
  7. **Shortcuts:** Canonical read-only list derived from `kAppShortcuts` representing only implemented key bindings in the app (`Space` global play/pause, `Ctrl + →` next track, `Ctrl + ←` previous track, `Ctrl + ↑` volume +5%, `Ctrl + ↓` volume -5%, `Esc` back, `←` / `→` seek, `Ctrl + Shift + G` glass diagnostic toggle, `Ctrl + K` search). Each shortcut displays its localized scope badge (`Global` vs `Now Playing`).
  8. **About:** Minimalist branding card with "Aestheticy" and "by mido" credit text.

---

## 13. Bundled Fonts Discovery (`lib/ui/theme/font_manager.dart`)

- **Discovery Mechanism:** `FontManager.loadAvailableFonts()` asynchronously inspects `FontManifest.json` via the asset bundle.
- **Safety & Fallback:** Only font families whose 3 weights (Regular 400, SemiBold 600, Bold 700) and `OFL.txt` exist and are registered in `pubspec.yaml` appear in `FontManifest.json`. If unparseable or missing, it safely falls back to `[FontOption.system]`.
- **Theme Stack:** When a bundled font is selected (e.g. `Inter`), `buildAppTheme(uiFont: 'Inter')` sets `fontFamily: 'Inter'` with `fontFamilyFallback: ['Segoe UI Variable', ...AppTypography.fontFamilyFallback]`, guaranteeing that glyphs missing in the chosen font (such as Arabic glyphs in a Latin-only font) render cleanly without tofu boxes.

---

## 14. Artist Display Names (`lib/ui/artist_names/`)

- **Scope & Store:** `ArtistNameStore` persists user-defined artist name translations and display preferences to `artist_display_names.json`.
- **Purely Display-Only Resolver:** Display names are resolved purely in the presentation layer via `context.displayArtist(rawArtist)` or `store.resolve(rawArtist, mode)`. Library database tags, file metadata, SQL indexes, and search tokens remain completely untouched.
- **Matching Rules:** Matching uses `TextNormalizer.normalize()` (pure Dart case folding, diacritic removal, and whitespace trim) for exact whole-string equality. Substring matching is strictly prohibited to avoid partial corrupted names.
- **Live Reactivity:** Wrapped in `ArtistNameScope`, updates to artist rules immediately refresh album details, track rows, artist cards, now-playing bars, and full-screen displays.

---

## 15. Arabic Numerals & Localization Formatter (`lib/ui/l10n/number_format.dart`)

- **Digit Mapping:** `localizeDigits(text, arabicNumerals: bool)` converts Western ASCII digits `0-9` to Arabic-Indic digits `٠-٩` (`U+0660`–`U+0669`).
- **Duration & Count Helpers:** `formatDuration()` formats `m:ss` or `h:mm:ss`, and `formatCount()` formats integer amounts, respecting the `arabicNumerals` setting when the interface language is Arabic.
- **Convenience Extensions:** `context.formatDurationLocalized(d)` and `context.formatCountLocalized(n)` read the ambient `SettingsScope` directly.

---

## 16. Decisions

- **D1:** All color tokens met or exceeded WCAG AAA and AA contrast ratios on `#0F1115` without requiring adjustments (`text` at 15.4:1, `textSecondary` at 7.8:1, `textMuted` at 5.6:1, `accent` at 12.3:1).
- **D2:** `GlassController` binds to `SettingsStore` as the single source of truth, guaranteeing consistent quality across app restarts.
- **D3:** `AppSettings.fromJson` validates string tokens against known sets and strictly falls back to field defaults on invalid values while ignoring unexpected keys.
- **D4:** Responsive `Wrap` layouts are used in `DesignGalleryScreen` to guarantee zero `RenderFlex` overflows on compact test or split viewports.
- **D5:** `textDirectionFor()` ignores whitespace, punctuation, brackets, and digits to determine direction strictly from the first strong character.
- **D6:** Flagship-first default: moved default glass quality to `GlassQuality.full` everywhere with saturation 1.5 boost composed with 30px blur, and expanded `GlassBlurBudget` capacity from 2 to 6 (`kMaxBlurredSurfaces = 6`). Beyond 6, surfaces fall back to `light`.
- **D7:** Pure Dart navigation model with `AppNavigator` avoids heavy router dependencies and supports seamless back navigation from detail views to list screens.
- **D8:** Overlay `Directionality` moved to `MaterialApp.builder` wrapping the root `Navigator`, ensuring tooltips, popup menus, dialogs, and snackbars automatically inherit RTL layout in Arabic.
- **D9:** Leaf-level stream listeners (`ValueListenableBuilder`/`StreamBuilder`) for player seekbar isolate position ticks, ensuring 0 rebuilds for metadata and the parent now-playing bar.
- **D10:** Disabled placeholders for upcoming features (Last.fm, Playlists, Favorites, Recently Played, Equalizer, Queue, Lyrics) retain accessible tooltips and 40% muted opacity without invoking external web browsers, processes, or network requests.
- **D11:** First launch onboarding (`WelcomeView`) shows username entry only when `userName` is empty in settings, clamping to 40 characters and immediately updating the top greeting.
- **D12:** `CoverPalette` extracts primary, secondary, and tertiary tones from album artwork using 12 hue bins (30° each). Target saturation is clamped to `<= 0.54` (ensuring 8-bit quantization never exceeds 0.55) and lightness is bounded between `0.25` and `0.60`. Multi-color extraction is cached in a 32-entry LRU cache, with deterministic hue shift derivation when fewer than 3 valid bins exist.
- **D13:** `GlassDensity.clear` provides a lighter glass surface variant with 22px blur and 0.08 tint in `full` mode (0.45 alpha in `light` mode), ideal for floating decorative elements and HUD overlays while respecting blur budget limits.
- **D14:** Ambient blob animation in `FullScreenView` runs on a single CustomPainter inside a dedicated `RepaintBoundary` capped to ~30 fps (`elapsed - lastTick >= 33ms`). The ticker automatically stops when `reduceMotion` is true or when app lifecycle enters `inactive`/`paused`, resuming on `resumed`.
- **D15:** `AppStrings.t` supports parameterized interpolation `{arg}` with fallback to the placeholder tag if an argument is omitted, verified by a strict source-code scanner test preventing unlocalized strings in `lib/ui/`.
- **D16:** Full-screen mode is implemented as an immersive in-app window fill that replaces the shell layout (releasing bottom bar blur budget slots) rather than an OS-level window resize or maximize. Back navigation and `Esc` return cleanly to the previous destination (`nowPlaying` or previous library view).
- **D17:** Settings screen wraps its entire card in a single `GlassSurface` and renders inner sections with plain translucent containers (`AppColors.fillGlass`), consuming only 1 blur budget slot and leaving ample capacity for floating elements and background layers.
- **D18:** Audio engine parameters are strictly applied via `AudioSettingsApplier`. Invalid or unmounted audio device IDs at startup are safely ignored without overwriting user settings, preventing configuration loss when devices are temporarily disconnected.
- **D19:** Font discovery dynamically parses `FontManifest.json` at runtime instead of hardcoding available fonts. If the asset manifest is missing or empty, it strictly defaults to `FontOption.system`.
- **D20:** Artist display name translation is strictly decoupled from the library repository and database; it operates as an in-memory display resolver using `TextNormalizer` to ensure original tag integrity while providing personalized multilingual names.
- **D21:** `BuildContext.t` prioritizes `SettingsScope.maybeOf(context)?.settings.language` to allow instantaneous live switching between English and Arabic throughout all views without requiring full application restarts.
- **D22:** Localized audio errors: `AudioSettingsError { unsupported, failed }` standardizes engine error feedback, allowing the UI to present localized explanations (`settings.audio.errorUnsupported` and `settings.audio.errorFailed`) in both English and Arabic without leaking raw technical strings or persisting unapplied states.
- **D23:** Centralized shortcuts: `app_shortcuts.dart` serves as the sole authoritative source of truth for keyboard shortcuts across the application. Handlers match events using `matchesShortcut()` or helper functions (`isArrowUpKey`, `isArrowDownKey`, `isEnterKey`). A dedicated test verifies no files under `lib/ui/` reference `LogicalKeyboardKey` directly outside `app_shortcuts.dart`.
- **D24:** Equalizer trailing throttle & safe revert: Band adjustment throttles engine communication with a 50ms trailing timer to ensure rapid mouse drags never saturate the audio thread while guaranteeing the final value always reaches the engine. If the engine reports failure, the in-memory slider reverts to the last good gain without saving to disk.
- **D25:** Signal path strict fidelity: Only verified engine getters and nullable `AudioStreamInfo` fields are displayed. Resampling and output device formats are explicitly documented as engine-managed and not reported. The summary verdict never claims "bit-perfect" or "unaltered" to maintain complete technical honesty.
- **D26:** Quick Search token discard: Fast typing uses an incrementing `_activeQueryToken` to discard out-of-order asynchronous responses, guaranteeing that stale search results never overwrite current input.
- **D27:** Display-only translated artist search: Searching for an artist's Arabic display name inspects `ArtistNameStore` first to locate original tagged names, then queries the library repository with original keys, keeping SQLite database contents completely untouched.
- **D28:** Play tracking & scrobbling rules: A playback session is counted (`counted = 1`) when listened duration reaches $\min(0.50 \times \text{duration}, 240\text{s})$ on tracks with duration $\ge 30\text{s}$. Uncounted short sessions are persisted on session close only if listened duration $\ge 5000\text{ms}$. Loops via repeat-one or replaying the same track generate isolated independent sessions.
- **D29:** Non-blocking session persistence & lazy resume: `session.json` is debounced (1s), saves playback position at most every 10s while playing, and applies saved position lazily via `armResume()` on the first load of the identical track without any audible burst or auto-playback.
- **D30:** Diagnostics logging & privacy sanitization: `AppLogger` records to `logs/aestheticy.log` with automatic 1 MB log rotation preserving up to 3 archive files (`.1.log`..`.3.log`). Usernames, filesystem directories, API keys, and sensitive tokens are strictly scrubbed, and messages are truncated to 500 characters.

---

## 18. Equalizer & Audio Panels (`lib/ui/audio_panels/`)

- **State & Persistence (`EqStore`):** Persists configuration to `eq_settings.json` via atomic writes, debounced disk writes (400ms), and corrupt-file fallback to `.bad`. Stores `enabled` (bool), 10 band gains (`-12.0` to `+12.0` dB), `preampDb` (`-12.0` to `+12.0` dB), `presetId`, and up to 20 custom presets (name trimmed 1..24 characters, case-insensitive unique).
- **Built-in Presets:**
  - Flat: `[0, 0, 0, 0, 0, 0, 0, 0, 0, 0]`, Preamp `0 dB`
  - Warm: `[3, 3, 2, 1, 0, 0, -1, -1, -2, -2]`, Preamp `-3 dB`
  - Bass Boost: `[6, 5, 4, 2, 0, 0, 0, 0, 0, 0]`, Preamp `-6 dB`
  - Vocal: `[-2, -2, -1, 1, 3, 3, 2, 1, 0, -1]`, Preamp `-3 dB`
  - Bright: `[-1, -1, 0, 0, 0, 1, 2, 3, 4, 4]`, Preamp `-4 dB`
- **Controller (`EqController`):** Manages engine communication with a 50ms trailing throttle for live drags. Band editing marks the active preset as `'custom'`. Live band dragging reverts on engine failure and returns `AudioSettingsError`. Startup applies EQ gains and preamp via `applyAll()` only if `engine.capabilities.equalizer` is true.
- **Audio Panels Screen (`AudioPanelsView`):**
  - Responsive two-column desktop layout (EQ flex 640, Signal path flex 552) stacking vertically below 1100dp. Consumes exactly 2 blurred surfaces (`GlassDensity.regular`), staying well within the 6-surface budget.
  - 10 vertical band sliders laid out low-to-high strictly left-to-right (`Directionality(textDirection: TextDirection.ltr)`) across both English and Arabic.
  - Interactive preset chips row with inline "Save preset" creation field, validation feedback, and deletion support for user presets.
  - Preamp slider, 0 dB center reference line, keyboard navigation (0.5 dB step; 2.0 dB with Shift), double-tap reset, and accessible frequency semantic labels (`31Hz`, `62Hz`, etc.).

---

## 19. Signal Path Pipeline (`lib/ui/audio_panels/signal_path_model.dart`)

- **4-Stage Pipeline:**
  1. **Source:** Stream format and container, sample rate, bit depth, channel configuration, bitrate, and lossless badge derived purely from `AudioStreamInfo`.
  2. **Equalizer:** Equalizer state (enabled / disabled), active preset name, preamp gain, and per-band dB adjustments.
  3. **ReplayGain:** Mode (`off`, `track`, `album`) and preamp gain in dB.
  4. **Output:** Output device name, exclusive mode status, and explicit note regarding engine-managed device rate and buffer format.
- **Verdict & Technical Truth:**
  - When all processing is disabled, the panel displays "Direct output (processing off)".
  - When EQ or ReplayGain is active, it displays "Processed".
  - Strictly avoids "bit-perfect" or "unaltered" claims since OS mixers and engine decoders may apply internal resampling or dithering.
- **Interactive Actions:**
  - "Copy details": Copies complete plain-text technical summary to the clipboard.
  - "Turn off processing": Instantly disables EQ and sets ReplayGain to off with inline feedback.

---

## 20. Quick Search Overlay (`lib/ui/quick_search/`)

- **Trigger & Activation:** Activated globally via `Ctrl + K` or by calling `toggleQuickSearch()`. Dismissed by `Esc`, second `Ctrl + K`, or clicking the background scrim.
- **Debounced Parallel Queries:** 120ms debounce before dispatching concurrent repository queries (`searchArtists`, `searchAlbums`, `search`).
- **Section Caps:** Results are strictly capped to 4 artists, 4 albums, and 8 tracks to guarantee responsive rendering and compact display.
- **Keyboard Navigation:** Arrow keys (`ArrowUp`, `ArrowDown`) navigate linearly through flat search results across sections; `Enter` activates the focused item (opens artist detail, album detail, or immediately plays the track).
- **Display-Only Translated Matching:** Matches queries against Arabic display names via `ArtistNameStore` without modifying library repository queries or database contents.

---

## 21. Playback, History & Diagnostics Settings

- **Playback Resume:**
  - Configured via `resumeSession` boolean setting in `AppSettings`.
  - When enabled, player queue, current track index, position, repeat mode, and shuffle state are automatically saved to `session.json` and restored on next app launch.
  - When disabled, session saving is completely bypassed and previous saved sessions are ignored.
- **Listening History Card:**
  - Displays total scrobbled tracks count using `LibraryRepository.playEventCount(countedOnly: true)`.
  - "Clear history" triggers inline two-stage confirmation (`Cancel` / `Clear now`), preventing accidental data loss.
  - Upon confirmation, calls `clearPlayEvents()` and displays a localized SnackBar confirmation.
- **Diagnostics Card:**
  - "Copy diagnostic report": Generates and copies a comprehensive, PII-sanitized markdown diagnostic report (`buildDiagnosticReport`) including application version, OS platform, audio engine capabilities, active output device, library counts, settings state, and recent log tail.
  - "Copy log folder path": Resolves and copies the absolute filesystem directory path containing rotating logs (`aestheticy.log`).

---

## 22. Shared Track Table (`lib/ui/library/track_table.dart`)

Phase 3c extracts a reusable desktop table component `TrackTable` from `TracksView`:
- **Columns:**
  - Row position `#` (swaps to animated equalizer bars when actively playing; shows a warning circle if the file is missing).
  - Artwork thumbnail (falls back to calm dark music note icon).
  - Title (emphasized primary text).
  - Artist (rendered via `context.displayArtist`, routed to artist detail on click).
  - Album (secondary text, routed to album detail on click).
  - Duration (formatted mm:ss localized).
  - Trailing action button (opens `TrackActionsMenu`).
- **Dimmed Missing Files:** Tracks whose files are missing from the library (e.g. from an imported M3U) render dimmed at 40% opacity with a localized "Not in library" label and disabled play actions, preventing crash loops.
- **Used Across Views:** `TracksView`, `AlbumDetailView`, `PlaylistDetailView`, `FavoritesView`, and `RecentlyPlayedView` all share this identical table component without visual regressions.

---

## 23. Track Actions Menu (`lib/ui/library/track_actions_menu.dart`)

Every row in `TrackTable` and album detail views exposes a unified `TrackActionsMenu` via both **right click** (secondary tap anywhere on the row) and the **"more" (three dots) icon button**:
- **Menu Actions:**
  - **Play:** Immediately clears the queue and starts playback of the selected track.
  - **Play next:** Inserts the track immediately after the currently playing song without interrupting playback.
  - **Add to queue:** Appends the track to the end of the active playback queue.
  - **Add to playlist (Submenu):** Dynamically lists all user playlists; tapping one appends the track. Includes a "New playlist..." item triggering the creation dialog.
  - **Star rating (Submenu):** Displays 1 to 5 star items with an active checkmark on the current rating, plus a "Clear rating" item.
  - **Remove from playlist / Move actions:** Displayed contextually when invoked from `PlaylistDetailView`.
- **Dialogs:** Localized modal glass dialogs for "New playlist", "Rename playlist", and "Delete playlist" with validation (1..60 chars, duplicate prevention) and keyboard support (`Enter` submits, `Esc` dismisses).

---

## 24. User Collections Screens (`lib/ui/library/`)

### Playlists View (`PlaylistsView`)
- Responsive grid of glass cards representing user playlists.
- Each card displays derived album artwork (from the first resolvable song), playlist title, track count, and formatted total duration.
- Card context menu allows renaming, deleting, and exporting as M3U.
- Top bar features a "New playlist" glass button and "Import M3U" button.
- Localized empty state when no playlists exist, with "New playlist" and "Import M3U" action buttons.

### Playlist Detail View (`PlaylistDetailView`)
- Back button navigation restoring previous destination history.
- Large cover art thumbnail and header displaying title, track count, and total duration.
- "Play" and "Shuffle" buttons (automatically skipping any missing/unindexed files).
- "Export M3U" button exporting playlist to `.m3u8` with UTF-8 BOM.
- Interactive `TrackTable` with row reordering (Move up, Move down) and removal.

### Favorites View (`FavoritesView`)
- Displays all favorited tracks in reverse chronological order (`newest favorite first`), synchronously bound to in-memory `UserCollections.favoriteTracks`.
- "Play" and "Shuffle" header controls.
- Reactive live addition and removal: when an item is favorited or unfavorited, heart icons and rows update immediately in the same frame without asynchronous repository reloads.
- Localized empty state when no favorites exist.

### Recently Played View (`RecentlyPlayedView`)
- Displays up to 200 distinct tracks recently played (`counted = 1`), newest play session first.
- "Play" button playing the full recent history in order.
- Localized empty state when listening history is empty.

---

## 25. Player Controls: Heart & Star Ratings

### Heart Favorite Toggle
- **Bottom Bar (`BottomNowPlayingBar`):** Compact heart icon button adjacent to the track title. Toggles favorite state with instant visual feedback and localized tooltips (`track.favorite` / `track.unfavorite`).
- **Now Playing Views (`NowPlayingView` / `FullScreenView`):** Heart toggle button placed adjacent to track metadata.
- **States:** Outlined heart in muted text color when un-favorited; filled heart in coral/accent when favorited.

### 5-Star Rating Control
- Available in desktop two-column `NowPlayingView` and `TrackActionsMenu`.
- Displays 5 interactive star icons:
  - Hover highlights target stars.
  - Clicking star `N` assigns an `N`-star rating.
  - Clicking the current star rating clears the rating to 0.

---

## 26. Visual Compromises & Architectural Decisions

- **Star Rating Column Omission in TrackTable:** In a minimum window width of 1000px (with 200px sidebar, 48px padding, leaving ~752px content width), adding a dedicated 5-star column cramped the Title, Artist, and Album columns. Per prompt guidelines, star ratings were omitted from the shared table columns to preserve layout readability and are accessed via `TrackActionsMenu`, the bottom bar, and `NowPlayingView`.
- **Bottom Bar Heart Button Layout:** Using standard `IconButton` with default 8px padding caused a 5.0px RenderFlex overflow inside the 62px constrained bottom bar info column. Replaced with `Tooltip` + `InkResponse` (18x18 bounded box, 16px icon) providing full touch target responsiveness without vertical overflow.

---

## 27. Known Limitations

- **Local Build Workload & Audio Engine:** Local compilation of native Windows `.exe` binaries is disabled due to absence of Visual Studio C++ build tools; all native binaries are compiled via GitHub Actions CI. libmpv audio engine playback is not exercised by local test suites and requires testing on the GitHub Actions Windows desktop build artifact.
- **Headless Performance Benchmarks:** In unit and widget tests, frame timing callbacks operate within simulated clock dispatchers. Real GPU raster and build times must be evaluated directly on the Windows release executable using the Design Gallery.
- **Glass Fallback Re-acquisition:** A GlassSurface that fell back to `light` because the blur budget was full does not re-acquire a slot until quality changes.
- **Tools > Last.fm Placeholder:** Last.fm integration in the sidebar is currently a disabled placeholder with a neutral icon; no scrobbling, authentication, or external web browsing is active.
- **Missing Bundled Font Assets:** Font asset files for Inter, IBM Plex Sans Arabic, Noto Sans Arabic, and Cairo are not yet committed under `assets/fonts/`. Per architecture rules, no external font downloads are permitted; until font files are placed on disk, the UI font picker offers "System default".

---

## 28. Windows Desktop Integration & Platform Services (Phase 3c, Prompt 3)

### 28.1 Platform Interfaces Architecture (`lib/platform/`)
All native Windows integrations are encapsulated behind lightweight, testable interfaces in `lib/platform/`. Application features and UI components interact exclusively with these abstract contracts:
- **`MediaSessionService`:** Controls OS media session (System Media Transport Controls / SMTC), metadata presentation, timeline progress, playback status, and media button event streams (`play`, `pause`, `next`, `previous`, `stop`).
- **`SleepInhibitor`:** Manages OS sleep/idle execution states (`acquire()`, `release()`).
- **`TrayService`:** Manages system tray icon, tooltips, localized context menu items, and interaction event streams (`iconClicked`, `menuItem`).
- **`WindowService`:** Manages desktop window life cycle, close event interception (`setPreventClose`), visibility toggle (`show`, `hide`), focus, and process termination (`destroy`).
- **Fakes (`FakeMediaSessionService`, `FakeSleepInhibitor`, `FakeTrayService`, `FakeWindowService`):** Deterministic in-memory fakes recording every call for full unit and widget test verification without calling real OS APIs or plugins.

### 28.2 Resolved Package Versions & Dependency Architecture
- **`smtc_windows: 1.1.0`:** Interacts with Windows System Media Transport Controls via WinRT. Requires Rust toolchain in CI (`rustup default stable`).
- **`tray_manager: 0.5.3`:** Interacts with Windows notification area tray icon and context menus via standard Flutter platform channels.
- **`window_manager: 0.4.3`:** Interacts with Win32 desktop window APIs via standard Flutter platform channels.
- **Dependency Version Pinning Decision:** `tray_manager 0.8.x` and `window_manager 0.6.x` incorporate Dart Native Assets C-builder hooks (`cnativeapi`), which require a local MSVC C++ compiler during `flutter test`. To preserve local development workflows without requiring Visual Studio C++ (per project constraints), `tray_manager` was pinned to `0.5.3` and `window_manager` to `0.4.3`. These versions rely purely on standard Flutter platform channels and execute cleanly across local unit and widget test suites.

### 28.3 System Media Transport Controls (SMTC) & Media Keys
- **Implementation:** `lib/platform/windows/smtc_media_session.dart` and pure-Dart controller `lib/features/integration/media_session_controller.dart`.
- **Metadata Presentation:** Synchronizes track title, artist name, and album title with OS SMTC. The artist string passes through `ArtistNameStore.displayArtist` matching current app language and bilingual display mode. Artwork is mapped from `AudioSource.extras['coverKey']` via `CoverCache` to local file URIs.
- **Timeline Throttling:** Timeline progress updates are throttled to at most once per second during continuous playback, but emitted immediately on seek, pause, and track transition.
- **Hardware Media Keys & In-App Keyboard Shortcuts:** Hardware media keys are received directly through SMTC. In-app media shortcuts (`LogicalKeyboardKey.mediaPlayPause`, `mediaTrackNext`, `mediaTrackPrevious`) are registered in `kAppShortcuts` and handled via `CallbackShortcuts` in `lib/main.dart` when the application window is focused.
- **Settings Reactivity:** Toggling `mediaControls` in Settings immediately disables or re-initializes SMTC live without application restart. Plugin exceptions are caught, logged, and surfaced in diagnostics without interrupting audio playback.

### 28.4 Tray Icon & Desktop Close Behavior
- **Asset Registration:** Reused `windows/runner/resources/app_icon.ico` copied to `assets/tray/app_icon.ico` and registered in `pubspec.yaml`.
- **Close Interception:** `WindowService.setPreventClose(true)` intercepts window close requests.
- **Quit vs Tray Modes:**
  - `closeBehavior: 'quit'` (default): Initiates orderly app shutdown via `AppShutdownCoordinator`, then destroys window and exits.
  - `closeBehavior: 'tray'`: Saves a synchronous session snapshot, hides the desktop window, and leaves audio playback active in the background.
- **Tray Interactions:** Clicking the tray icon toggles window visibility (`show` / `hide`). The localized context menu contains Show, Play/Pause (dynamically reflecting current playback state), Next, Previous, and Quit (which triggers full shutdown).

### 28.5 Application Shutdown Coordinator (`AppShutdownCoordinator`)
- **Location:** `lib/features/integration/app_shutdown.dart`.
- **Fast Close & Execution Flow (Idempotent & Failure-Tolerant):**
  1. **Immediate Close UI Response:** On close/quit, immediately pauses audio output and hides desktop window via `WindowService.hide()` so close feel is instantaneous.
  2. **Step 1 (Synchronous & First):** Synchronous session snapshot (`SessionSaver.saveSnapshotSync`) directly persists latest playback position and state before asynchronous teardown.
  3. **Parallel Teardown with 1.5s Timeout:** Runs independent disposal steps concurrently via `Future.wait` with 1500ms timeout per step:
     - `PlayRecorder.dispose()`
     - `SettingsStore.flush()`
     - `MediaSessionService.disable()`
     - `SleepInhibitor.release()`
     - `TrayService.hide()`
  4. **Duration Timing:** `AppLogger` logs individual step durations in milliseconds and total shutdown duration.
  5. **Last Step:** `AppLogger.flush()` is executed as the final step before `WindowService.destroy()`.
- Handled uniformly for window close requests, tray Quit activations, and `AppLifecycleListener` shutdown events.

### 28.6 Sleep Prevention (`SleepInhibitor` & `SleepController`)
- **Implementation:** `lib/platform/windows/win32_sleep_inhibitor.dart` and `lib/features/integration/sleep_controller.dart`.
- **Mechanism:** Direct Win32 `kernel32.dll` call to `SetThreadExecutionState` via `dart:ffi`.
- **Execution Flags:**
  - `0x80000001` (`ES_CONTINUOUS | ES_SYSTEM_REQUIRED`): Prevents system sleep while allowing monitors to enter low-power sleep.
  - `0x80000000` (`ES_CONTINUOUS`): Releases sleep prevention lock.
- **Reactivity:** Automatically acquired when playback enters `playing` and `preventSleepWhilePlaying` is true; immediately released when paused, stopped, track completes, or the setting is disabled live.

### 28.7 Settings UI & Diagnostics Integration
- **Settings View:** Windows Integration card presented conditionally when running on Windows (or during testing via `isWindowsOverride`). Exposes:
  - Media Controls toggle switch.
  - Prevent Sleep toggle switch.
  - Close Behavior segmented selector ("Quit", "Minimize to tray").
- **Diagnostics Report:** `buildDiagnosticReport` includes Windows integration status lines (`SMTC: active/disabled/unavailable`, `Sleep inhibitor: active/idle/unavailable`, `Tray: active/disabled/unavailable`, `Close behavior: quit/tray`) without exposing system paths or personal data.

### 28.8 Known Limitations & Integration Notes
- **Local Native Execution:** As Visual Studio C++ is not installed on the development PC, real SMTC and tray plugins run exclusively in GitHub Actions release builds. All local behavior is fully verified using platform abstraction fakes and contract tests.
- **Win32 Raw Key Simulator:** Flutter's test raw event simulator on Windows omits `mediaTrackNext` and `mediaTrackPrevious` virtual keycodes. Tests dispatch synthetic key events directly to focus nodes and verify activator acceptance deterministically.

---

## 29. Queue View (`lib/ui/queue/queue_view.dart`) — Phase 4, Prompt 2

### 29.1 Overview & Navigation
- **Destination:** Added `AppDestination.queue` to `AppNavigator`.
- **Access Points:**
  - Bottom player bar queue button (`bottom_now_playing_bar.dart`).
  - "Open queue" text button in the Up Next section of Now Playing (`now_playing_view.dart`).
- **Return Behavior:** Esc key or back button returns to the previous screen. If opened from Now Playing, Esc returns directly to Now Playing.

### 29.2 Header & Summary
- **Header Structure:** Title ("Queue" / "قائمة الانتظار"), localized item count, bullet separator, and total duration of upcoming tracks (`HH:MM:SS` or `MM:SS`).
- **Actions:**
  - **Clear upcoming:** Calls `controller.clearUpcoming()`, disabled when no upcoming tracks remain.
  - **Clear all:** Displays confirmation dialog with warning; on confirm, stops playback and empties queue completely.
  - **Save as playlist:** Primary action button invoking the save workflow (Section 29.5).

### 29.3 List Architecture & Virtualization
- **Single List with Visual Groups:** Built in active playback order with three distinct visual zones:
  - **History:** Items preceding the active cursor (`index < currentIndex`), dimmed with 0.50 opacity.
  - **Current Item:** Emphasized with accent border and background highlight, accompanied by `_PlayingIndicator` that dynamically reflects playing vs paused state via `controller.stateStream`.
  - **Upcoming:** Standard track rows remaining in queue.
- **Lazy Rendering (5,000+ Items at 60 FPS):** Uses `ReorderableListView.builder` with fixed `itemExtent: 56.0` to eliminate layout recomputation. Rebuilds occur strictly on `queueChangeStream` and `currentStream` (never per-frame position ticks).
- **Auto-Scroll:** Opening the view scrolls the current track into view instantly. While the user has not manually scrolled, track transitions smoothly center the new current track (or instantly when `reduceMotion` is enabled).

### 29.4 Row Interactions & Shortcuts
- **Reordering:** Drag handle utilizing `ReorderableDragStartListener`. Reorder callback maps indices accurately across forward and backward movements (`widget.controller.moveInQueue`).
- **Item Selection & Delete:** Single-click selects row and focuses view. Pressing `Delete` key calls `controller.removeFromQueue(index)` on the selected track (ignored if an `EditableText` text field is currently focused).
- **Jump to Track:** Tapping jumps immediately to track via `controller.playTrack(index)`.
- **More Actions Menu:**
  - "Play next" (`controller.playNextFromQueue`).
  - "Remove" (`controller.removeFromQueue`).
  - "Add to playlist" (nested submenu).
  - "Move up" / "Move down" (single-step reorder for keyboard/accessibility).
  - "Go to album" / "Go to artist" (navigates via existing `AppNavigator` methods).

### 29.5 Save as Playlist Workflow
- **Dialog:** Prompts for playlist name with a pre-filled localized default (`Queue YYYY-MM-DD` / `قائمة الانتظار YYYY-MM-DD`, respecting `usesArabicIndicDigits`).
- **Validation:** Inline empty-name error ("Name cannot be empty") and duplicate-name validation matching existing playlist behavior.
- **Order Preservation:** Preserves active playback order (history, current, upcoming) across shuffle on and off.
- **Filtering & Feedback:** Non-library tracks (e.g. invalid URIs) are filtered out, and the skipped count is detailed in the confirmation SnackBar with a "View playlist" action button.

### 29.6 Architectural Decisions
- **SessionSaver & MediaSession Integration:** `SessionSaver` already subscribes to `controller.queueChangeStream` with `debounce: false` so queue mutations persist immediately without extra plumbing. `MediaSessionController` listens to `currentStream` to update SMTC states.
- **Playing Indicator State Isolation:** Current row playback state is tracked inside a lightweight `_PlayingIndicator` stateful widget listening to `controller.stateStream` to ensure zero re-render overhead for the 5000-item queue list on play/pause toggles.

### 29.7 Known Limitations
- Multi-row selection is not yet supported.
- Slide-over queue panel on desktop is planned for a later phase (currently a full main content destination).

---

## 30. Mini Player & Windows Full Screen Coordination (`lib/ui/mini_player/`, `lib/platform/`) — Phase 4, Prompt 3

### 30.1 Overview & Architecture
Phase 4, Prompt 3 introduces a native desktop Mini Player mode and real Windows Full Screen mode:
- **Single Window Architecture:** Rather than spinning up a secondary desktop window or secondary Flutter engine (which introduces complex inter-engine memory isolation, IPC sync, and media key contention), Aestheticy resizes and reconfigures the primary native window via `WindowService`.
- **Decoupled Business & Audio State:** All background controllers—`PlaybackController`, `PlaybackQueue`, `AudioEngine`, `MediaSessionController` (SMTC), `TrayWindowController`, `PlayRecorder`, and `SessionSaver`—are constructed in `main.dart` above both `AppShell` and `MiniPlayerView`. They remain active, unthrottled, and fully operational regardless of whether the normal shell, mini player, or full screen view is mounted.

### 30.2 WindowService Contract & Testing Platform
- **Contract Interface (`lib/platform/window_service.dart`):**
  - `Future<WindowGeometry> getGeometry()`: Reads current position, size, maximized state, and full-screen state in an immutable `WindowGeometry` record.
  - `Future<void> applyGeometry(Offset position, Size size)`: Atomically updates window position and size.
  - `Future<void> setAlwaysOnTop(bool isAlwaysOnTop)`: Configures window z-order pinning.
  - `Future<void> setResizable(bool isResizable)`: Locks window borders in mini mode to prevent visual distortion.
  - `Future<void> setFullScreen(bool isFullScreen)`: Enters or exits native OS full-screen mode.
  - `Future<void> maximize()` / `Future<void> unmaximize()`: Controls maximized window state.
  - `Future<Size> getDisplaySize()`: Returns the display resolution in logical pixels via `DisplaySizeProvider` (derived from `PlatformDispatcher` / `View` display metrics without adding external packages).
- **Windows Implementation (`lib/platform/windows/windows_window_service.dart`):**
  - Backed by `window_manager` 0.4.3.
  - Every call is guarded by try/catch with class-only logging (`AppLogger.error(e.runtimeType.toString())`), guaranteeing native window API failures never crash the app.
- **Fake Implementation (`lib/platform/fake_platform_services.dart`):**
  - `FakeWindowService` implements the identical interface, sequentially recording all invocations into a `calls` list for deterministic assertion in widget and unit tests without requiring native desktop bindings or C++ compilation.

### 30.3 Mini Player Controller & Geometry Management
`MiniPlayerController` (`lib/ui/mini_player/mini_player_controller.dart`) is a plain `ChangeNotifier` owning `MiniPlayerMode` (`normal` or `mini`). The app always starts in `normal` mode.
- **Entering Mini Mode (`enter()`):**
  1. If already in mini mode, no-op (idempotent).
  2. Queries current window geometry via `getGeometry()` and remembers it.
  3. If currently in full screen, calls `setFullScreen(false)` first.
  4. If currently maximized, calls `unmaximize()`.
  5. Sets `setResizable(false)` to fix window dimensions.
  6. Calculates placement coordinates:
     - Target sizes: Wide layout = `480 x 170` logical px; Square layout = `340 x 440` logical px.
     - Presets:
       - `bottomRight`: Clamped to screen right and bottom with 16 px side margin and 64 px taskbar bottom margin.
       - `topCenter`: Horizontally centered, 16 px from top.
       - `remember`: Uses `miniPlayerLastX` / `miniPlayerLastY` if entirely contained within display bounds; falls back to `bottomRight` if off-screen or uninitialized.
  7. Applies position and size via `applyGeometry()`.
  8. Configures `setAlwaysOnTop(miniPlayerAlwaysOnTop)`.
  9. Flips mode to `mini` and notifies listeners.
- **Exiting Mini Mode (`exit()`):**
  1. If not in mini mode, no-op (idempotent).
  2. If position preset is `'remember'`, records current window X/Y coordinates into `AppSettings`.
  3. Releases always-on-top (`setAlwaysOnTop(false)`).
  4. Restores resizability (`setResizable(true)`).
  5. Restores original window geometry (size, position, and re-maximizes if previously maximized).
  6. Flips mode to `normal` and notifies listeners.
- **Live Adaptation:**
  - Toggling shape (`setShape` / `toggleShape`) resizes the window dynamically, keeping the top-left corner clamped within display boundaries.
  - Toggling pin (`toggleAlwaysOnTop`) immediately updates `windowService.setAlwaysOnTop` and persists `miniPlayerAlwaysOnTop` to settings.

### 30.4 Responsive Mini Player UI (`lib/ui/mini_player/mini_player_view.dart`)
- **Constraint-Driven Layout:** Automatically chooses between Wide (`BoxConstraints.maxWidth >= 400`) and Square layouts based on available box constraints rather than static settings, ensuring clean rendering in any container size.
  - **Wide Layout (480x170):** Cover artwork on the leading side; title, artist (with `textDirectionFor` and ellipsis), seekbar (`NowPlayingSeekBar`), and glass transport controls (`previous`, `play/pause`, `next`, `favorite`, `pin`, `expand`) on the trailing side.
  - **Square Layout (340x440):** Prominent square cover artwork on top, followed by track title/artist, seekbar with elapsed and remaining timestamps, and centered glass transport controls.
- **Empty State:** Calm localized label (`"Nothing playing"` / `"لا يوجد تشغيل حالياً"`) with disabled controls.
- **Glass & Resource Budget:** Uses at most a single background gradient layer derived from album art palette (`paletteForCover`) with `GlassSurface` (falling back to solid `AppColors.base` when glass is disabled). Zero continuous CPU animation loops while paused or hidden.

### 30.5 Shortcuts & Window Full Screen Coordination
- **Keyboard Shortcuts:**
  - `Ctrl + M`: Registered in `kAppShortcuts` (`AppShortcutId.miniPlayer`, scope `global`). Toggles or enters mini player mode.
  - `F11`: Registered in `kAppShortcuts` (`AppShortcutId.toggleFullScreen`, scope `global`). Toggles native full-screen mode on and off.
  - `Esc`: In mini player mode, exits to normal mode. In full screen mode, exits back to previous navigation destination.
  - `Space` & Chords: Play/pause and seek/skip chords remain functional across both full screen and mini player.
- **Real Full Screen Coordination:**
  - Entering `AppDestination.fullScreen` records whether the window was maximized, then invokes `windowService.setFullScreen(true)`.
  - Exiting full screen calls `windowService.setFullScreen(false)`, and if the window was previously maximized, restores maximized state via `windowService.maximize()`.
  - Entering mini player while in full screen automatically exits full screen first, restores normal window geometry, and then shrinks to mini mode.
  - On application shutdown (`app_shutdown.dart`), step 7 calls best-effort `windowService?.setFullScreen(false)` to prevent leaving the Windows desktop in an invalid full-screen state.

### 30.6 Architectural Decisions & Trade-Offs
1. **Single Native Window vs Secondary Window:**
   - *Decision:* Reconfigured the main desktop window via bounds animation instead of spawning a second native Win32 window or Flutter view.
   - *Rationale:* Multi-window Flutter on Windows requires multiple engine instances or complex platform channels, creating IPC synchronization overhead, race conditions in audio playback state, and conflicting system media transport key bindings. Resizing the main window is lightweight, reliable, instantaneous, and maintains a single authoritative UI state.
2. **Display Size Calculation Without New Dependencies:**
   - *Decision:* Sourced display dimensions via `PlatformDispatcher.instance.views` / `View.of(context)` logical pixel metrics through an injectable `DisplaySizeProvider` function.
   - *Rationale:* Avoided adding heavy third-party display querying packages, keeping `pubspec.yaml` pinned and locked.
3. **Tray Menu Toggle Limitation:**
   - *Decision:* Did not inject a dynamic "Mini player" menu item into the tray menu.
   - *Rationale:* `TrayService` and `TrayMenuLabels` have a strict 5-item immutable contract (`playPause`, `next`, `previous`, `show`, `quit`). Adding a dynamic 6th item would break existing cross-platform contract tests and integration points without native C++ plugin updates. Mini mode toggling is provided via bottom bar icon, full screen view icon, settings view, and the `Ctrl+M` global shortcut.
4. **Isolated Seekbar & Favorite Button Reusability:**
   - *Decision:* Reused `NowPlayingSeekBar` and `PlayerFavoriteButton` directly from existing components rather than duplicating slider or favorite logic.
   - *Rationale:* Ensures identical seek-scrubbing behavior, armed-resume edge-case handling, and favorite state responsiveness across the entire app.

---

## 31. Phase 4, Prompt 4 — Full Screen Performance, Seek, Shortcuts, Volume HUD & Albums by Year

### 31.1 Full Screen Hang Fix & Ambient Isolation (`lib/ui/now_playing/full_screen_view.dart`, `lib/ui/shell/app_shell.dart`)
- **Ticker Isolation:** `FullScreenViewState` drives the 30 fps ambient animation phase through a dedicated `ValueNotifier` listened to solely by the background blob `CustomPainter(repaint:)` inside its own `RepaintBoundary`. Page-level `setState` is never invoked per frame, keeping lyrics lists and controls free of tick rebuilds while preserving lifecycle pause (`inactive`/`paused`) and `reduceMotion` shutdown.
- **Static Decorative Glass:** The two decorative `GlassSurface` shapes are static inside individual `RepaintBoundary` wrappers instead of repositioning on every ticker frame, preserving the visibility toggle setting.
- **Serialized OS Full Screen Transitions:** `AppShellState._onNavigatorChange` funnels `getGeometry`, `setFullScreen`, and `maximize` through a single-flight transition queue that re-checks current desired destination/state after each `await`, preventing interleaved F11/Esc/Mini toggles from leaving the native window in an inconsistent state.

### 31.2 Interactive Full Screen Seek Bar (`lib/ui/now_playing/now_playing_seek_bar.dart`)
- Supports hover expansion (`2 dp` resting track -> `6 dp` active track with visible thumb and time labels), pointer hover auto-hide pause (`FullScreenView` keeps top controls visible while hovering or scrubbing), click seek, throttled drag scrub (`>= 32 ms` / commit on release) with time tooltip, idle `armResume` updates, RTL right-edge fill alignment, keyboard/Semantics slider actions (`increase`/`decrease`), and timer cleanup on `dispose()`.

### 31.3 Unified Playback Keys, Volume Wheel, Root HUD & Cheat Sheet
- **`GlobalPlaybackKeysHandler` (`lib/ui/settings/app_shortcuts.dart`, mounted in `AppShell` and `MiniPlayerView`):** Unifies `Space` release play/pause, `Space+Arrow` track skip, `ArrowLeft`/`ArrowRight` seek (`120 ms` repeat throttle), `Ctrl+ArrowUp`/`Ctrl+ArrowDown` global volume (`60 ms` throttle, `+/-5%`), plain `ArrowUp`/`ArrowDown` volume active *only* in Full Screen and Mini Player, and `?` / `Ctrl+/` cheat sheet toggle, while respecting focused `EditableText`, modals, and sliders.
- **Bottom Bar Volume Wheel & Root `VolumeHudOverlay` (`lib/ui/shell/bottom_now_playing_bar.dart`, `lib/ui/shell/volume_hud.dart`, `lib/main.dart`):** Pointer scroll events over the bottom bar adjust volume `+/-5%`, absorb vertical scroll propagation, and display a non-interactive (`IgnorePointer`) root HUD overlay across both `AppShell` and `MiniPlayerView` (`1s` hold fade, `0 ms` with `reduceMotion`).
- **Keyboard Shortcuts Cheat Sheet (`lib/ui/settings/shortcuts_cheat_sheet_dialog.dart`):** Accessible from Settings and `?` / `Ctrl+/`, grouping all `kAppShortcuts` by `AppShortcutScope` (`Global`, `Now playing`, `Full screen & Mini`) with formatted key chips, `Esc` dismissal, Arabic RTL localization, and compact viewport safety.

### 31.4 Albums Grouped by Release Year (`lib/ui/library/albums_view.dart`)
- When `AppSettings.albumSort == 'year'`, pure `groupAlbumsByYear(albums)` partitions albums by positive release year descending (newest first), placing `null` or `<= 0` years into a trailing `"Unknown year"` (`albums.unknownYear`) section, and sorting albums within each section alphabetically by artist then title.
- Rendered via a lazy `CustomScrollView` (`SliverPadding` + `SliverToBoxAdapter` localized year/count headers + lazy `SliverGrid` or `SliverFixedExtentList`) across all three view modes (`square`, `wide`, `list`), preserving live search filtering, Arabic numerals/RTL layout, and smooth scrolling across `2000+` albums.

### 31.5 Decisions & Windows Manual Testing Checklist
- **Decisions:** Full screen `NowPlayingView(showHeader: false)` omits the header sync-offset controls (kept exclusively on the Lyrics page); `VolumeHudOverlay` sits above both `AppShell` and `MiniPlayerView` so volume keys and wheel feedback work identically in normal, full screen, and mini player modes.
- **Known Limitations / Windows Manual Testing Checklist (GitHub Actions build artifact):**
  - Rapid `F11`, `Esc`, and `Ctrl+M` full-screen / mini-player toggles under real Win32 `window_manager` geometry.
  - Mini player live window resize and screen-bounds clamping when toggling mini lyrics and shapes (`wide` vs `square`) on real DPI displays.
  - Actual audible smoothness of software `fadeGain` ramps (`250 ms` start, `120 ms` resume, `120+60+250 ms` switch, `100 ms` pause, `<= 145 ms` stop/exit) and pause-safe paused-jump behavior via libmpv (`mpv_audio_kit`).
  - Hardware mouse wheel volume over bottom bar, Full Screen ambient 30 fps smoothness, and per-track `lyrics_offsets.json` persistence across restarts.

---

## 32. Phase 4, Prompt 4B — Refinements from Real Testing (Seek, Lyrics, Volume HUD, Frameless Mini Player & Albums Sort Direction)

### 32.1 Full Screen Seek Bar Box & Overlay (`lib/ui/now_playing/full_screen_view.dart`)
- **Fixed Layout Box:** The bottom seek bar occupies a fixed 36 dp height box anchored to the bottom edge in every state. The track line is a constant 4 dp height at a fixed vertical offset (`bottom: 16 dp`).
- **Overlay Decoupling:** Elapsed and total timestamps and the drag scrub tooltip are rendered as an overlay `Positioned` layer above the bar inside a `Stack`. Hovering and dragging change only the thumb diameter (scaling from 0 to 12 dp over 140 ms) and fill opacity. Neither hovering nor dragging changes the bar's layout bounds, eliminating any vertical jumping.
- **Preserved Interactions:** Retains click-to-seek, 120 ms throttled dragging with tooltip commit, RTL fill direction, idle armed-resume updates, semantics actions, and auto-hide suppression during hover or drag.

### 32.2 Smooth Lyrics Follow After Seek (`lib/features/lyrics/lyrics_controller.dart`, `lib/ui/lyrics/lyrics_view.dart`)
- **Seek / Jump Auto-Follow Restore:** Any seek operation or playback jump `>1.5 s` cancels the manual auto-follow pause immediately, re-engaging active line tracking without waiting for the 4-second user-scroll timeout.
- **Unified Offset Calculation & Refinement:** `_scrollToLine` computes target scroll offsets using measured layout metrics where available or line index estimates, followed by a post-frame check that animates smoothly to exact line positions without visual glitches.

### 32.3 User-Only Lyrics Scrollbar (`lib/ui/lyrics/lyrics_view.dart`)
- **Discreet Visibility:** Mounted inside a `RawScrollbar` with ambient `ScrollConfiguration(scrollbars: false)`. The scrollbar thumb appears strictly during user mouse wheel or pointer drag gestures and fades out after 1 second of inactivity.
- **Hidden on Programmatic Scrolls:** Programmatic auto-follow scrolls never reveal the scrollbar thumb.

### 32.4 Interactive Volume HUD & Material Decoration Fix (`lib/ui/shell/volume_hud.dart`)
- **No Yellow Double-Underline:** Wrapped in `Material(type: MaterialType.transparency)` with `DefaultTextStyle.merge(decoration: TextDecoration.none)`, completely resolving the missing Material ancestor default underline on Windows desktop.
- **Interactive Controls:**
  - Pointer hover pauses the auto-hide timer; exiting restarts the 1.2-second fade-out timer.
  - Mouse wheel scrolling directly adjusts volume `+/-5%` with clamping.
  - Interactive volume bar supports direct click seeking and 60 ms throttled drag scrubbing across both LTR and RTL directions.
  - Integrated mute button with in-memory volume backup: clicking toggles mute/unmute, while external volume adjustments automatically restore playback from mute.
  - When hidden, the HUD wraps in `IgnorePointer(ignoring: !visible)` to prevent phantom hit test interception.

### 32.5 Frameless Mini Player with Extended Lyrics (`lib/platform/*`, `lib/ui/mini_player/*`)
- **Native Frameless Window:** Added `setFrameless(bool)` and `startDragging()` to `WindowService`. `WindowsWindowService` toggles `TitleBarStyle.hidden` (`windowButtonVisibility: false`) on mini enter and restores `TitleBarStyle.normal` on mini exit.
- **Whole-Background Drag:** The entire mini player background surface handles native window dragging via `GestureDetector(onPanStart: (_) => windowService.startDragging())`, while excluding interactive controls (buttons, seek bar, and lyrics view).
- **Single-Flight Serialized Transitions:** Mini controller transition driver runs through an atomic lock loop, preventing rapid enter/exit toggles from corrupting window state.
- **Close Button (`mini_player_close`):** Restores native window frame and dispatches either tray hide (in `'tray'` close mode) or graceful shutdown coordinator execution and window destruction (in `'quit'` close mode).
- **Expanded Mini Lyrics (`LyricsViewDensity.mini`):** Replaces the single-line strip with an expanded `LyricsView(density: LyricsViewDensity.mini)` sized at `480x320` wide and `340x620` square when lyrics are enabled, while preserving compact `480x170` and `340x440` dimensions when lyrics are disabled. Uses compact typography (18/20 pt, height 1.3, alignment 0.40) and centered fallback placeholders.

### 32.6 Albums Sort Direction Toggle (`lib/ui/library/albums_view.dart`, `lib/ui/library/library_header.dart`)
- **Direction Toggle Button (`albums_sort_direction`):** Positioned beside `sort_button` in the albums header with a 140 ms `AnimatedRotation` arrow flip (0 ms with `reduceMotion`) and localized tooltips (`albums.sortAscending` / `albums.sortDescending`).
- **State & Reset:** Backed by `AppSettings.albumsSortReversed` (default `false`); switching the sort key in `sort_button` resets `albumsSortReversed` to `false`.
- **Sorting Logic:**
  - Non-year sort modes reverse the album list.
  - Year sort mode reverses the year group sequence (oldest first when reversed) while keeping the `"Unknown year"` section pinned at the end, and preserving within-group alphabetical sorting by artist then title.

---

## 33. Phase 4, Prompt 5 — Seek Bar Restore, Lyrics Polish, Artist Categories, Dither Noise, Clickable Names, Wheel Volume

### 33.1 Full Screen Seek Bar: Final Design (`lib/ui/now_playing/full_screen_view.dart`)
- **Slender Bottom Anchor:** Restores the slim, minimalist aesthetic: a 3 dp visible line (white fill over faint translucent track, zero knob/thumb, zero time row) pinned directly to the absolute bottom edge of the screen (`bottom: 0`) without `SafeArea` padding. Position, height, and visual appearance are identical in all states (idle, hover, drag, playing, paused).
- **Hit Test Strip:** A 28 dp tall transparent hit area flush with the bottom screen edge (`bottom: 0`). Clicking anywhere seeks to that horizontal fraction (RTL mirrored). Dragging scrubs with a 120 ms throttle and commits upon release.
- **Overlay Tooltip:** While dragging only, an overlay timestamp tooltip floats directly above the user's cursor as an independent `Positioned` layer in the root page `Stack`, disappearing upon drag end without shifting or resizing the seek bar track.
- **Auto-Hide Pause:** Hovering or scrubbing over the 28 dp strip prevents full-screen playback controls from auto-fading.

### 33.2 Lyrics Unsynced Notice & Soft Word Fade (`lib/ui/lyrics/lyrics_view.dart`)
- **Unsynced Notice:** For plain text lyrics, displays "Lyrics aren't synced" / "كلمات غير متزامنة" as a centered, muted caption at the top of the lyrics view. It appears exclusively when hovering over the lyrics view (200 ms `AnimatedOpacity`, 0 ms with `reduceMotion`) as an `IgnorePointer` overlay, strictly preserving underlying scroll offsets and layout metrics. Excluded from synced lyrics, Full Screen, and Mini Player. Exposed to screen readers via `Semantics`.
- **Soft Word Fade (Feathered Edge):** Enhanced LRC per-word progress fills left-to-right (right-to-left in RTL) with a feathered edge (~0.6x line height wide) via `LinearGradient` stops around the active word fraction. Finished words remain at full solid text opacity; upcoming words stay at dim opacity. Completed words hold opacity without snapping or flickering. Falls back to a 200 ms opacity cross-fade when motion is reduced or tickers are inactive.

### 33.3 Artist Page: Release Categories (`lib/features/library_view/release_kind.dart`, `lib/ui/library/artist_detail_view.dart`)
- **Release Classifier:** A pure Dart classifier categorizing albums into `ReleaseKind` (`albums`, `singles`, `eps`, `compilations`, `appearsOn`) based solely on existing library models:
  1. Album artist is "Various Artists" / "VA" or compilation flag set -> `Compilations`.
  2. Artist is featured/track-level only (not album artist) -> `Appears on`.
  3. Title ends with "- Single" / "(Single)" -> `Singles`. Ends with "- EP" / "(EP)" or last word "EP" -> `EPs`.
  4. Owned track count & duration: 1-3 tracks under 20 min -> `Singles`; 4-6 tracks -> `EPs`; 7+ tracks (or 1-3 tracks >= 20 min) -> `Albums`.
  5. Tracks without album -> `Singles`.
- **Category Filter Chips:** Horizontal chip row above artist tracks showing category count with `localizeDigitsText`. Hidden if only one category exists. Tapping filters the lazy track list while preserving active sort direction. Resets to "All" whenever a different artist opens.

### 33.4 Shared Dither Noise (`lib/ui/theme/dither_noise.dart`)
- **Deterministic Noise Texture:** Generates a deterministic 128x128 RGBA noise tile in code with seeded random grayscale values and ~3.5% baked alpha (`ui.decodeImageFromPixels`), cached globally in `DitherNoise`.
- **DitherOverlay Widget:** A static `IgnorePointer` + `RepaintBoundary` overlay repeating the noise tile across surfaces using `ImageShader` and `TileMode.repeated`.
- **Gradient Banding Elimination:** Integrated across `FullScreenView`, `AmbientBackground`, `NowPlayingView`, and `MiniPlayerView` to eliminate dark gradient banding. Skipped entirely when `GlassQuality.off` is selected.

### 33.5 Clickable Artist & Album Names (`lib/ui/now_playing/metadata_link.dart`)
- **Interactive Metadata:** Visible artist and album labels across Bottom Bar, Now Playing, and Full Screen are interactive `MetadataLink`s with subtle 1 dp underline on hover, pointer cursor, and Enter/Space keyboard triggers.
- **Collaborations / Multi-Artist Menu:** Detects delimiters (`,`, `;`, `/`, `&`, `feat.`, `ft.`, `featuring`) via `ArtistSplitter`. Tapping a multi-artist label displays a calm popup menu with translated artist choices; tapping one opens that artist's page. Single artists navigate directly.
- **Full Screen Safety:** Calls `navigator.goBack()` prior to navigation so target pages open in the main application window.
- **Empty / Missing Fallback:** Missing metadata shows unclickable fallback labels ("Unknown Artist" / "Unknown Album") without cursor or underline styles.

### 33.6 Mouse Wheel Volume Across All Surfaces (`lib/ui/shell/volume_wheel_region.dart`)
- **Unified Wheel Region:** `VolumeWheelRegion` wraps the bottom bar speaker button, bottom bar volume popup, Now Playing slider row, and `VolumeHudOverlay`.
- **Stepping & Accumulation:** Discrete mouse wheel notches step volume by `+/-0.05` (`+/-5%`). Continuous trackpad deltas accumulate to 40 logical pixels before stepping `+/-0.05`. Clamped to `[0.0, 1.0]`. Direction flip or 300 ms pause resets the accumulator.
- **HUD Feedback:** Triggers `VolumeHudController.show()` on changes and auto-hides after the standard timeout.

### 33.7 Decisions & Known Limitations
- **Decision (Slender 3 dp Full Screen Seek Bar)**: Replaces expanding hover seek bar with a fixed 3 dp hairline stuck to the bottom screen edge, paired with an independent drag-scrub tooltip overlay in the root Stack to eliminate vertical layout jumps.
- **Decision (Dither Noise Memory Safety)**: Deterministic 128x128 RGBA image tile decoded once into `ui.Image` and cached for the process lifecycle; disposed with the app. Uses zero disk assets and zero native dependencies.
- **Known Limitation (Partial Local Albums)**: If an album in the local library is partially downloaded/owned (e.g., only 1-2 tracks from a 12-track album), the classifier heuristics categorize it by owned track count and duration as a `Single` rather than an `Album`, as remote release metadata is not queried in offline-first mode.

---

## 34. Phase 4, Prompt 6 — Queue Sections & Drag Animation, Real Navigation History Stack, Full Screen Double Click, RTL Guards

### 34.1 Queue View: Sections, Animated Reorder & Row Actions (`lib/ui/queue/queue_view.dart`, `queue_content.dart`)
- **Sections & Collapsible Earlier Rows (FX2):** Entries before `currentIndex` are hidden by default behind one calm session-scoped collapsible row `"Earlier in the queue (N)"` (`queue_earlier_toggle`, localized digits, expanding in place with a 180 ms transform/opacity animation respecting `reduceMotion`) so playing from the middle of an album does not imply earlier tracks already played. Expanded earlier rows render dimmed (`0.50` opacity) and remain playable. Visible entries show Now Playing, `"Next in queue"` (user-queued upcoming tracks), and `"Next from <context or Up next>"` (context-queued tracks); section headers display only when both upcoming groups exist simultaneously. Headers display `"N upcoming"` (`queue.upcomingCount` / `queue.noUpcoming`, current excluded), with the total count shown only in the expanded-state tooltip (`queue.totalInQueue`).
- **Index Mapping, Selection & Scroll Stability:** Every operation (play, drag reorder, `Alt+Up`/`Alt+Down`, delete, menu actions, `"Clear upcoming"`) maps visible list indices back to original queue indices. While collapsed, hidden earlier rows are unreachable via `Up`/`Down`, `Ctrl+A`, or `Shift` range selection, and scroll position does not jump when the current track changes. `Previous`/`Next` and `PlayRecorder` behavior remain unchanged.
- **Unique Entry Keys:** Rows are keyed by `ValueKey('queue_row_${entry.id}')` rather than URI strings, ensuring multiple occurrences of the same track have distinct render state and only the currently active entry is marked as playing.
- **Drag & Settling Animation:** Dragging lifts the row with opacity and scale over 140 ms, neighboring rows slide out over 200 ms (`Curves.easeOutCubic`), and dropped rows settle over 200 ms (0 ms with `reduceMotion`). Drops across section boundaries retain entry `isUserQueued` flags without unprovoked changes.
- **Row Menu & Keyboard Shortcuts:** Each row provides right-click and hover action menus: Play next, Add to queue, Move to top of Up next, Move to bottom, Remove, Go to artist, and Go to album. Keyboard shortcuts `Alt+Up` and `Alt+Down` move the selected upcoming item one position up or down.

### 34.2 Navigation: Real History Stack (`lib/ui/shell/app_navigator.dart`, `app_shell.dart`)
- **50-Entry Stack:** Replaced internal boolean flags with a linear history of `NavEntry { id, destination, album, artist, playlist, viewState }` capped at 50 entries.
- **Suppression:** Pushing an entry equal to current is ignored; pushing an entry matching the immediate previous entry performs `goBack()` rather than duplicating history.
- **Scroll Offset Preservation:** `_ViewStateRestorer` in `AppShell` automatically captures and restores scroll offsets for all 9 list views (`Albums`, `Artists`, `Tracks`, `AlbumDetail`, `ArtistDetail`, `Playlists`, `PlaylistDetail`, `Favorites`, `RecentlyPlayed`) when navigating back and forward.
- **Keyboard & Mouse Navigation:** `Alt+Left` and `Alt+Right` trigger `goBack()` and `goForward()`. Hardware mouse buttons 4 and 5 (back/forward) navigate through history.

### 34.3 Full Screen Double Click Play/Pause (`lib/ui/now_playing/full_screen_view.dart`)
- **Empty Area Double Click:** Double clicking empty or non-interactive areas of `FullScreenView` toggles playback state between play and pause. Single clicks perform no action.
- **Confirmation Indicator:** Displays a calm ~600 ms center icon fade (120 ms fade-in, 480 ms fade-out) showing a 56 dp play or pause icon over a soft glass pill. The widget is completely unmounted from the tree upon animation completion. Sets duration to zero when `reduceMotion` is enabled.
- **Interaction Absorption:** Interactive elements (seek bar, buttons, metadata links, lyric lines) absorb double clicks without toggling playback or showing the indicator.

### 34.4 RTL Guards & Directional Standards (`test/ui/rtl_guard_test.dart`)
- **Directional Icons:** Directional icons (back, forward, chevron pointing to next item) use `matchTextDirection: true` or `Icons.auto_mirrored`. Media transport controls (play, pause, skip_next, skip_previous) stay physical according to desktop player conventions.
- **RTL Guard Test:** Validates that `lib/ui/` contains zero unmirrored directional icons, zero unapproved physical layout tokens outside the documented allowlist (`kAllowedPhysicalTokens`), and asserts all 9 list-like views render cleanly in RTL at 1280x800 without RenderFlex overflows.

### 34.5 Decisions
- **Decision (ViewStateRestorer via Global Keys & ScrollControllers)**: Scroll preservation stores explicit `pixels` in `NavEntry.viewState` keyed by `nav.currentEntry.id`, avoiding full page destruction while guaranteeing deterministic offset recovery on back/forward navigation.
- **Decision (Hit Rect Disambiguation for Double Click)**: Rather than adding delayed `onDoubleTap` handlers directly to interactive children (which would introduce a 300 ms delay on single taps), `FullScreenView` determines whether double clicks occurred on interactive controls via bounding rect checks against registered keys (`_seekBarKey`, `_topBarKey`, `_lyricsKey`, `_controlsColumnKey`).
- **Decision (Transform.flip for RTL Icons)**: `GlassIconButton` and `GlassPillButton` use `Transform.flip(flipX: true)` when `matchTextDirection` is true and text direction is RTL, avoiding non-const `IconData` constructor warnings while maintaining perfect RTL mirroring.

---

## 35. Phase 4, Prompt 9A — Calm Home Screen (`lib/ui/home/*`)

### 35.1 Navigation & Entry (`app_navigator.dart`, `sidebar.dart`, `app_shell_destination_view.dart`)
- **First Sidebar Item & Default Start:** `AppDestination.home` is the first enum value and first sidebar tile (`sidebar_home`) and serves as the default start destination whenever the library has at least one folder; empty libraries continue to show `WelcomeView`.
- **History Preservation:** Navigation between Home, Library, Detail views, Settings, and Back/Forward history works identically through `AppNavigator`.

### 35.2 Three-Element Layout (`home_view.dart`, `home_hero_card.dart`, `home_media_row.dart`)
1. **Greeting & Hero Card:** Live time-of-day greeting (`morning` 05:00–11:59, `afternoon` 12:00–16:59, `evening` 17:00–20:59, `night` 21:00–04:59) using saved `AppSettings.userName` (or neutral greeting when blank, updated live when edited in Settings), placed above a single `GlassSurface` hero card (`GlassDensity.clear`, within the 6-blur budget). Shows active Now Playing art, title, artist, and play/pause; when idle, shows a "Resume last session" card from `SessionStore` or a calm "Quiet and ready" card.
2. **Continue Listening:** One lazy horizontal `ListView.separated` shelf of up to 8 recently played albums (`recentAlbumsPlayed`), rendered with `CoverCache` thumbnails (`AlbumCoverImage`, `cacheSize: 160`) and zero `BackdropFilter` inside row cards.
3. **One Daily Rotating Row:** `HomeController` picks one non-empty candidate deterministically by local calendar date (`daysSinceEpoch % nonEmptyCandidates.length`) among `recentlyAddedAlbums`, `forgottenFavorites`, `onThisDay`, and `mostPlayedThisMonth`, with a localized title and subtle "why this row" caption.
- **Empty History & Read-Only Safety:** When all rows are empty, renders a single calm empty-history card instead of empty shelves; query errors are logged and hide only the failing row; reads continue normally in `UserDataAccessMode.safeReadOnly`.

---

## 36. Phase 4, Prompt 9B — Calm Listening Stats Screen (`lib/ui/stats/*`)

### 36.1 Navigation & Range Selection (`stats_date_range.dart`, `stats_controller.dart`)
- **Sidebar Destination:** `AppDestination.stats` sits under the Library group (`sidebar_stats`).
- **Local-Time & DST-Safe Ranges:** `StatsDateRange` calculates `This week` (Monday start in English, Saturday start in Arabic), `This month`, `This year`, and `All time` with local midnight calendar arithmetic safe across leap-year, month/year, and DST transitions, alongside immediately preceding period windows for percentage delta comparisons (including zero-previous `isNew` / flat handling).
- **Read-Only Queries:** `StatsController` combines `playEventsBetween`, `topTracksInRange`, `topArtistsInRange`, `topAlbumsInRange`, `distinctTracksFirstPlayedInRange`, and the schema-qualified `listeningByWeekdayAndHour` query on `SqliteHistoryAnalytics`, continuing to operate cleanly in `UserDataAccessMode.safeReadOnly` and surfacing errors calmly through `ErrorPresenter` with retry.

### 36.2 Ordered Layout & CustomPainter Visualizations (`stats_view.dart`, `widgets/*`)
1. **Header & Range Selector:** Title plus `SettingsSegmentedControl<StatsRange>` wrapped responsively for narrow windows and large text scales.
2. **Summary Tiles (4 max):** Listening time (+ previous-period delta), Plays counted (with distinct tracks/artists subtitle), Newly discovered tracks, and Busiest day, localized via `StatsFormatters` and obeying `arabicNumerals`.
3. **Daily / Monthly Listening Bars (`StatsBarChartPainter`):** Pure `CustomPainter` rendering 7 trailing daily bars (`This week`), 30 trailing daily bars (`This month`), 12 monthly bars (`This year`), or active monthly history (`All time`), with baseline zero ticks, RTL mirroring, hover tooltips, and keyboard focus semantics.
4. **Weekly Listening Activity (`StatsHeatmapPainter`):** Calm 7 × 24 heat strip ordered by locale week start (`EN` Mon..Sun, `AR` Sat..Fri), discrete 5-step accent alpha levels, localized weekday/hour ticks, and per-cell hover/focus readouts.
5. **Top 10 Ranked Lists:** Top tracks (tap plays via `PlaybackController`), top artists, and top albums (tap navigates via `AppNavigator`) using cached `CoverCache` thumbnails (`AlbumCoverImage`), plus a calm empty state ("Play something and your stats appear here") when no history exists.

---

## 37. Phase 4, Prompt 9C — Monthly Wrapped & Weekly Listening Recap (`lib/features/wrapped/*`, `lib/ui/wrapped/*`)

### 37.1 RecapBuilder & Eligibility (`lib/features/wrapped/recap.dart`, `recap_builder.dart`)
- **Pure-Dart Period Summaries:** `RecapBuilder` reuses `StatsDateRange` and existing read-only `LibraryRepository` analytics queries (`playEventsBetween`, `topTracksInRange`, `topArtistsInRange`, `topAlbumsInRange`, `distinctTracksFirstPlayedInRange`, `listeningByWeekdayAndHour`) with an injectable clock.
- **Metrics & Highlights:** Produces `totalMinutes`, `playsCounted`, `topArtist`, top 5 `topTracks`, `topAlbum`, `newTracksDiscovered`, separate `busiestDay` (highest play count) and `longestListeningDay` (highest listening ms), and deterministic rule-based `RecapPersonality` (`nightOwl`, `earlyBird`, `albumListener`, `explorer`, `steadyListener`).
- **Thresholds & Selectable Months:** Monthly Wrapped unlocks at 20 counted plays (`minMonthlyCountedPlays`); months with fewer plays show a calm "Not enough listening yet" card with counted-play progress (`availableMonths()` includes only months containing data).

### 37.2 Matte Pager Flow & Offscreen 1080x1350 PNG Share (`lib/ui/wrapped/*`, `wrapped_image_exporter.dart`)
- **Entry Points & Navigation:** `AppDestination.wrapped` opens cleanly from `StatsView` (monthly Wrapped button `stats_wrapped_button` and the `StatsActivityHeatmap` "Weekly recap" button `stats_weekly_recap_button`). `HomeView` stays focused on greeting, hero card, "Continue listening", and the daily rotating row (FX1a removed the Home Wrapped button).
- **8-Card Matte Flow:** Swipe/arrow pager supporting Left/Right keyboard navigation (mirrored cleanly in RTL), month selector limited to months with history, `CoverCache` artwork, `arabicNumerals` formatting, and `reduceMotion`-aware page transitions.
- **Shareable 1080x1350 PNG:** Renders `WrappedPosterCard` offscreen via `RenderRepaintBoundary.toImage` using the bundled `Roboto` asset font (`pubspec.yaml`) + platform Arabic fallbacks, cover-palette matte background, and `"Aestheticy by mido"` footer. Directory selection strictly uses `FilePicker.getDirectoryPath` (never `saveFile`), enforces `.png`-only extension (`aestheticy-wrapped-<yyyy-MM>.png` or `aestheticy-week-<yyyy-Www>.png`), prompts before overwriting an existing `.png`, writes atomically via temp sibling + flush + rename (`WrappedImageExporter`, allowlisted in `no_user_file_writes_test.dart`), shows an `"Open folder"` SnackBar action via `PlatformServices.openFolder`, and routes errors through `ErrorPresenter`.

---

## 38. Phase 4, FX1b — Handwritten Welcome Intro (`lib/ui/intro/*`)

### 38.1 Pure-Dart Pen Engine (`hershey_text_layout.dart`, `intro_timeline.dart`, `intro_layout.dart`)
- **Hershey Script Simplex Layout:** `HersheyTextLayout` lays out ASCII 32–126 strings against the owner-provided `kHersheyScriptSimplex` table (`advance("Aestheticy") == 117`, `kHersheyCapLine = -12`, `kHersheyBaseLine = 9`, `kHersheyBottomLine = 21`) and converts strokes with 3+ points into cubic Beziers using uniform Catmull-Rom smoothing (`c1 = p1 + (p2 - p0) / 6`, `c2 = p2 - (p3 - p1) / 6`, duplicated endpoints; exact start/end points preserved).
- **Timeline (`IntroTimeline`):** Normal 3.8 s timeline (`0.0–0.35 s` background fade-in, `0.35–1.15 s` `"Welcome to"`, `1.0–2.5 s` `"Aestheticy"`, `2.3–3.1 s` user line, hold to `3.4 s`, `3.4–3.8 s` fade-out and `1.0 -> 1.02` scale) using `easeInOutSine` on written length. `reduceMotion` uses a 1.6 s fade-only timeline (`400 ms` fade-in together, `900 ms` hold, `300 ms` fade-out, scale `1.0`).
- **Layout Math (`IntroLayoutMath`):** `heroWidth = clamp(windowWidth * 0.62, 520, 1200)`, `welcomeScale = heroScale * 0.39`, `userScale = heroScale * 0.51`, 1% horizontal inset, 2.5% vertical gap clearing the `"y"` descender, centering the 3-text union box (never only the hero). Horizontally mirrored in Arabic RTL (Arabic welcome top-right, user bottom-left) while keeping `"Aestheticy"` LTR Latin.

### 38.2 Overlay, Painter, Fallback & Settings (`intro_overlay.dart`, `intro_pen_painter.dart`, `intro_pen_path.dart`)
- **Cached Progressive Painter:** `IntroPenPath` builds `ui.Path`, `ui.PathMetric`, and pen-tip lookup samples once per text/scale; `IntroPenTextPainter` strokes with round caps/joins (`0.8 * scale` hero, `0.65 * scale` secondary), 3% per-stroke pen-lift pauses capped at 25% total, and a two-circle pen tip (filled `0.5x` stroke width + 12% alpha outer circle, zero blur).
- **Non-Drawable Unicode Fallback:** Strings with characters outside ASCII 32–126 (e.g., Arabic `"أهلاً بك في"`, emoji, combining marks) render in the app's normal font matched to the optical width budget and reveal via a soft `ShaderMask` gradient wipe (RTL for RTL scripts, plain fade under `reduceMotion`), with zero blur.
- **Integration & Settings:** Mounted once per launch in a `Stack` above `AppShell` in `AestheticyApp` (main window only, never in `MiniPlayerView`, never delaying bootstrap). Click, `Escape`, or `Enter` skips with a 200 ms fade without consuming `Space` or media keys. Controlled by `AppSettings.showIntro` (default `true`, toggle in Settings Playback section) and `AestheticyApp.introEnabled` test override.

---

## 39. Phase 4, QW1 — Output Device Loss Notice & Stream Quality Badge
- **Device Loss Notice & Picker (`app_shell.dart`, `output_device_picker_dialog.dart`, `settings_playback_sections.dart`):** `SettingsAudioSection` exposes the localized `Pause when output device disconnects` toggle (`settings_pause_on_device_loss_switch`, backed by `AppSettings.pauseOnDeviceLoss`, default `true`). When `PlaybackController.deviceLossStream` emits (explicit device disconnected while playing, or `AudioErrorCode.deviceUnavailable` on `Play`), `AppShell` displays a floating `SnackBar` (`device_loss_snackbar`: `"Output device disconnected, playback paused"`) with a `"Choose device"` action that opens `OutputDevicePickerDialog` (`output_device_picker_dialog`) for quick device switching via `AudioSettingsApplier`.
- **Stream Quality Badge (`audio_quality_badge.dart`, `now_playing_controls.dart`, `bottom_now_playing_bar.dart`):** `AudioQualityBadge` renders calm localized tier pills (`Lossless` / `بدون فقدان`, `Hi-Res` / `دقة عالية`, `DSD`) from `AudioQualityClassifier` with a tooltip explaining the format, codec, and localized sample rate (`context.localizeDigitsText`). Displayed next to stream technical info inside `NowPlayingStreamInfoPill` and inside `BottomNowPlayingBar` (`BottomBarQualityBadge`) when `constraints.maxWidth >= 820 * textScale`, hiding cleanly on narrow widths without overflowing or rebuilding `BottomBarTrackInfo`.






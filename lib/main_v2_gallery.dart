import 'dart:async';

import 'package:flutter/material.dart';

import 'diagnostics/app_logger.dart';
import 'features/window_chrome/window_chrome.dart';
import 'platform/platform_services.dart';
import 'platform/window_service.dart';
import 'ui/glass/glass_quality.dart';
import 'ui/glass/glass_scope.dart';
import 'ui/l10n/app_strings.dart';
import 'ui/settings/app_settings.dart';
import 'ui/settings/settings_scope.dart';
import 'ui_v2/components/v2_button.dart';
import 'ui_v2/components/v2_inputs.dart';
import 'ui_v2/components/v2_scrollbar.dart';
import 'ui_v2/components/v2_surface.dart';
import 'ui_v2/gallery/gallery_fakes.dart';
import 'ui_v2/gallery/gallery_registry.dart';
import 'ui_v2/gallery/v2_gallery_host.dart';
import 'ui_v2/theme/v2_theme_builder.dart';
import 'ui_v2/theme/v2_theme_extension.dart';
import 'ui_v2/theme/v2_theme_id.dart';
import 'ui_v2/tokens/generated/v2_tokens.g.dart';

/// Configures the standalone gallery desktop window minimum size (`1000×600`)
/// strictly through the existing [WindowService] abstraction without touching
/// real app bootstrap, tray, settings, database, or audio services.
Future<void> configureV2GalleryWindow({
  WindowService? windowService,
}) async {
  final service = windowService ?? PlatformServices.createWindowService();
  try {
    await service.setPreventClose(false);
    await service.setMinimumSize(kV2DefaultWindowMinSize);
  } catch (e, st) {
    AppLogger.instance.warn(
      'V2Gallery',
      'Could not apply gallery minimum window size: ${e.runtimeType}',
      e,
      st,
    );
  }
}

/// Testable entry pipeline for the standalone UI v2 gallery executable.
///
/// Never initializes `AppBootstrap`, SQLite, `SettingsStore` disk storage,
/// `CoverCache`, `AppLogger` disk logs, or `libmpv`.
Future<void> runV2GalleryEntry({
  WindowService? windowService,
  void Function(Widget app)? appRunner,
  bool ensureBinding = true,
}) async {
  if (ensureBinding) {
    WidgetsFlutterBinding.ensureInitialized();
  }
  await configureV2GalleryWindow(windowService: windowService);
  final effectiveRunner = appRunner ?? runApp;
  effectiveRunner(const V2GalleryApp());
}

void main() {
  unawaited(runV2GalleryEntry());
}

/// Viewport frame presets applied to [V2ShellGallery] in `main_v2_gallery.dart`
/// so the shell can be judged at exact board dimensions.
enum V2GalleryFramePreset {
  /// Full board desktop size (`1440×900`), scaled to fit the gallery viewport.
  board1440(Size(1440.0, 900.0), 'v2Gallery.frame.1440'),

  /// Standard HD desktop size (`1280×720`).
  hd1280(Size(1280.0, 720.0), 'v2Gallery.frame.1280'),

  /// Minimum desktop window size (`1000×600`, exact when room allows).
  min1000(Size(1000.0, 600.0), 'v2Gallery.frame.1000'),

  /// Fill the remaining gallery window area without fixed framing.
  fill(null, 'v2Gallery.frame.fill');

  /// Fixed logical size for this preset, or `null` for [fill].
  final Size? frameSize;

  /// `AppStrings` key for the preset chip label.
  final String labelKey;

  const V2GalleryFramePreset(this.frameSize, this.labelKey);
}

/// Standalone Material application hosting the UI v2 galleries registered in
/// [kV2GalleryEntries], with global theme (5 themes) and EN/AR directionality
/// switchers and zero real app services.
class V2GalleryApp extends StatefulWidget {
  /// Initial theme applied to the gallery shell and hosted galleries.
  final V2ThemeId initialTheme;

  /// Initial interface language (`'en'` or `'ar'`).
  final String initialLanguage;

  /// Optional initial gallery entry ID from [kV2GalleryEntries]. When `null`,
  /// starts on the gallery chooser home page.
  final String? initialGalleryId;

  /// Initial frame preset applied when viewing the `shell` gallery.
  final V2GalleryFramePreset initialFramePreset;

  /// Optional override list of gallery entries (defaults to [kV2GalleryEntries]).
  final List<V2GalleryEntry>? entries;

  /// Creates a [V2GalleryApp].
  const V2GalleryApp({
    super.key,
    this.initialTheme = V2ThemeId.defaultTheme,
    this.initialLanguage = 'en',
    this.initialGalleryId,
    this.initialFramePreset = V2GalleryFramePreset.board1440,
    this.entries,
  });

  @override
  State<V2GalleryApp> createState() => _V2GalleryAppState();
}

class _V2GalleryAppState extends State<V2GalleryApp> {
  static const double _kCardWidth = 340.0;
  static const double _kCardBorderWidth = 1.0;

  late V2ThemeId _themeId;
  late String _language;
  String? _selectedGalleryId;
  late V2GalleryFramePreset _framePreset;
  late GallerySettingsStore _settingsStore;
  late GlassController _glassController;
  final ScrollController _homeScrollController = ScrollController();

  List<V2GalleryEntry> get _entries => widget.entries ?? kV2GalleryEntries;

  @override
  void initState() {
    super.initState();
    _themeId = widget.initialTheme;
    _language = widget.initialLanguage;
    _selectedGalleryId = widget.initialGalleryId;
    _framePreset = widget.initialFramePreset;
    _settingsStore = GallerySettingsStore(
      initialSettings: AppSettings(
        language: _language,
        arabicNumerals: _language == 'ar',
      ),
    );
    _glassController = GlassController(quality: GlassQuality.light);
  }

  @override
  void dispose() {
    _homeScrollController.dispose();
    _glassController.dispose();
    _settingsStore.dispose();
    super.dispose();
  }

  void _setLanguage(String next) {
    if (_language == next) return;
    setState(() => _language = next);
    _settingsStore.update(
      (s) => s.copyWith(
        language: next,
        arabicNumerals: next == 'ar',
      ),
    );
  }

  V2GalleryEntry? get _activeEntry {
    final id = _selectedGalleryId;
    if (id == null) return null;
    for (final entry in _entries) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final isArabic = _language == 'ar';
    final theme = buildV2Theme(
      themeId: _themeId,
      language: _language,
      hue: _themeId.isDynamic ? V2DynamicThemeTokens.songSampleTealHue : null,
    );

    return V2GalleryHost(
      child: SettingsScope(
        store: _settingsStore,
        child: GlassScope(
          controller: _glassController,
          child: MaterialApp(
            title: AppStrings.t('v2Gallery.title', language: _language),
            debugShowCheckedModeBanner: false,
            locale: Locale(_language),
            theme: theme,
            themeAnimationDuration: Duration.zero,
            builder: (context, child) => Directionality(
              textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
              child: child!,
            ),
            home: Builder(
              builder: (context) => _buildScaffold(context),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final active = _activeEntry;

    Widget body;
    if (active == null) {
      body = _buildChooserHome(context, tokens);
    } else {
      final galleryChild = KeyedSubtree(
        key: ValueKey<String>('v2_gallery_view_${active.id}'),
        child: active.builder(context, _themeId, _language),
      );
      body = active.id == 'shell'
          ? _buildFramedShell(context, tokens, galleryChild)
          : galleryChild;
    }

    return Scaffold(
      backgroundColor: tokens.ground,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildTopBar(context, tokens, showFramePresets: active?.id == 'shell'),
          Expanded(child: body),
        ],
      ),
    );
  }

  Widget _buildFramedShell(
    BuildContext context,
    V2ThemeTokens tokens,
    Widget child,
  ) {
    final frameSize = _framePreset.frameSize;
    if (frameSize == null) {
      return KeyedSubtree(
        key: const Key('v2_gallery_shell_frame_fill'),
        child: child,
      );
    }

    final media = MediaQuery.of(context);
    final fit = _framePreset == V2GalleryFramePreset.board1440
        ? BoxFit.contain
        : BoxFit.scaleDown;

    return ColoredBox(
      color: tokens.ground,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(V2Space.s3),
          child: FittedBox(
            fit: fit,
            child: DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(
                  color: tokens.borderDefault,
                  width: _kCardBorderWidth,
                ),
              ),
              child: MediaQuery(
                data: media.copyWith(size: frameSize),
                child: SizedBox(
                  key: const Key('v2_gallery_shell_frame'),
                  width: frameSize.width,
                  height: frameSize.height,
                  child: child,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar(
    BuildContext context,
    V2ThemeTokens tokens, {
    required bool showFramePresets,
  }) {
    return V2Surface(
      key: const Key('v2_gallery_top_bar'),
      kind: V2SurfaceKind.matte,
      elevation: V2SurfaceElevation.e1,
      borderRadius: 0.0,
      backgroundColor: tokens.surface1,
      borderColor: tokens.borderSubtle,
      borderWidth: _kCardBorderWidth,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: V2Space.s4,
        vertical: V2Space.s2,
      ),
      child: Wrap(
        spacing: V2Space.s3,
        runSpacing: V2Space.s2,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          V2Button(
            key: const Key('v2_gallery_home_button'),
            label: context.t('v2Gallery.home'),
            variant: _selectedGalleryId == null
                ? V2ButtonVariant.primary
                : V2ButtonVariant.secondary,
            size: V2ButtonSize.sm,
            onPressed: () => setState(() => _selectedGalleryId = null),
          ),
          for (final entry in _entries)
            V2Button(
              key: Key('v2_gallery_nav_${entry.id}'),
              label: context.t(entry.titleKey),
              variant: _selectedGalleryId == entry.id
                  ? V2ButtonVariant.primary
                  : V2ButtonVariant.ghost,
              size: V2ButtonSize.sm,
              onPressed: () => setState(() => _selectedGalleryId = entry.id),
            ),
          V2SegmentedControl<V2ThemeId>(
            key: const Key('v2_gallery_theme_switcher'),
            value: _themeId,
            semanticLabel: context.t('settings.appearance.theme'),
            options: [
              for (final id in V2ThemeId.values)
                V2SegmentedOption(
                  value: id,
                  label: context.t(id.nameKey),
                ),
            ],
            onChanged: (next) => setState(() => _themeId = next),
          ),
          V2SegmentedControl<String>(
            key: const Key('v2_gallery_language_switcher'),
            value: _language,
            semanticLabel: context.t('settings.interfaceLanguage'),
            options: [
              V2SegmentedOption(
                value: 'en',
                label: context.t('shell.langEn'),
              ),
              V2SegmentedOption(
                value: 'ar',
                label: context.t('shell.langAr'),
              ),
            ],
            onChanged: _setLanguage,
          ),
          if (showFramePresets)
            V2SegmentedControl<V2GalleryFramePreset>(
              key: const Key('v2_gallery_frame_switcher'),
              value: _framePreset,
              semanticLabel: context.t('v2Gallery.framePreset'),
              options: [
                for (final preset in V2GalleryFramePreset.values)
                  V2SegmentedOption(
                    value: preset,
                    label: context.t(preset.labelKey),
                  ),
              ],
              onChanged: (next) => setState(() => _framePreset = next),
            ),
        ],
      ),
    );
  }

  Widget _buildChooserHome(BuildContext context, V2ThemeTokens tokens) {
    return V2ScrollbarTheme(
      child: V2Scrollbar(
        controller: _homeScrollController,
        thumbVisibility: true,
        child: SingleChildScrollView(
          controller: _homeScrollController,
          padding: const EdgeInsetsDirectional.all(V2Space.s8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t('v2Gallery.title'),
                style: tokens.typography.display.copyWith(
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: V2Space.s2),
              Text(
                context.t('v2Gallery.homeSubtitle'),
                style: tokens.typography.body.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
              const SizedBox(height: V2Space.s6),
              Wrap(
                spacing: V2Space.s5,
                runSpacing: V2Space.s5,
                children: [
                  for (final entry in _entries)
                    SizedBox(
                      width: _kCardWidth,
                      child: V2Surface(
                        key: Key('v2_gallery_card_${entry.id}'),
                        kind: V2SurfaceKind.matte,
                        elevation: V2SurfaceElevation.e1,
                        borderRadius: V2Radius.lg,
                        backgroundColor: tokens.surface1,
                        borderColor: tokens.borderSubtle,
                        borderWidth: _kCardBorderWidth,
                        padding: const EdgeInsetsDirectional.all(V2Space.s5),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              context.t(entry.titleKey),
                              style: tokens.typography.headline.copyWith(
                                color: tokens.textPrimary,
                              ),
                            ),
                            const SizedBox(height: V2Space.s2),
                            Text(
                              context.t(entry.descriptionKey),
                              style: tokens.typography.body.copyWith(
                                color: tokens.textSecondary,
                              ),
                            ),
                            const SizedBox(height: V2Space.s4),
                            V2Button(
                              key: Key('v2_gallery_open_${entry.id}'),
                              label: context.t('v2Gallery.open'),
                              variant: V2ButtonVariant.primary,
                              size: V2ButtonSize.md,
                              onPressed: () =>
                                  setState(() => _selectedGalleryId = entry.id),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/lyrics/lyrics_controller.dart';
import 'package:aestheticy/features/lyrics/lyrics_models.dart';
import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/player_bar/player_bar_controller.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/features/side_panel/eq_panel_controller.dart';
import 'package:aestheticy/features/side_panel/lyrics_panel_controller.dart';
import 'package:aestheticy/features/side_panel/queue_panel_controller.dart';
import 'package:aestheticy/main_v2_gallery.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_album_card.dart';
import 'package:aestheticy/ui_v2/components/v2_button.dart';
import 'package:aestheticy/ui_v2/components/v2_chip_and_tabs.dart';
import 'package:aestheticy/ui_v2/components/v2_inputs.dart';
import 'package:aestheticy/ui_v2/components/v2_surface.dart';
import 'package:aestheticy/ui_v2/components/v2_track_row.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_fakes.dart';
import 'package:aestheticy/ui_v2/gallery/v2_gallery_host.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/player_bar/v2_player_bar.dart';
import 'package:aestheticy/ui_v2/shell/v2_sidebar.dart';
import 'package:aestheticy/ui_v2/side_panel/v2_eq_panel_tab.dart';
import 'package:aestheticy/ui_v2/side_panel/v2_lyrics_panel_tab.dart';
import 'package:aestheticy/ui_v2/side_panel/v2_side_panel.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

Widget _wrapV2(
  Widget child, {
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  String language = 'en',
  TextDirection? direction,
}) {
  final settings = GallerySettingsStore(
    initialSettings: AppSettings(
      language: language,
      arabicNumerals: language == 'ar',
    ),
  );
  final glass = GlassController(quality: GlassQuality.light);
  final dir = direction ?? (language == 'ar' ? TextDirection.rtl : TextDirection.ltr);
  return SettingsScope(
    store: settings,
    child: GlassScope(
      controller: glass,
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        locale: Locale(language),
        themeAnimationDuration: Duration.zero,
        theme: buildV2Theme(
          themeId: themeId,
          language: language,
          hue: themeId.isDynamic ? V2DynamicThemeTokens.songSampleTealHue : null,
        ),
        home: Directionality(
          textDirection: dir,
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
}

class _FixedLyricsRepository extends LyricsRepository {
  final LyricsResult result;
  _FixedLyricsRepository(this.result);

  @override
  Future<LyricsResult> resolve({
    required String filePath,
    required String title,
    required String artist,
    String? album,
    required int durationMs,
    required String mode,
  }) async => result;

  @override
  Future<LyricsDocument?> resolveLocal(String filePath) async =>
      result is LyricsResultFound ? (result as LyricsResultFound).document : null;

  @override
  Future<LyricsResult> resolveOnline({
    required String filePath,
    required String title,
    required String artist,
    String? album,
    required int durationMs,
  }) async => result;
}

void main() {
  group('V1 Item 1 — Focus and halos (no focus ring, 0.985 sink, soft inner shadow, light tokens)', () {
    testWidgets('V2Button, V2Chip, V2Tabs, V2TextField have no focus ring/halo and apply 0.985 sink + inner shadow', (
      tester,
    ) async {
      final btnFocus = FocusNode();
      final chipFocus = FocusNode();
      final inputFocus = FocusNode();
      addTearDown(() {
        btnFocus.dispose();
        chipFocus.dispose();
        inputFocus.dispose();
      });

      await tester.pumpWidget(
        _wrapV2(
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              V2Button(
                key: const Key('v1_btn'),
                label: 'Play',
                variant: V2ButtonVariant.secondary,
                focusNode: btnFocus,
                onPressed: () {},
              ),
              const SizedBox(height: 8),
              V2Chip(
                key: const Key('v1_chip'),
                label: 'Lossless',
                focusNode: chipFocus,
                onPressed: () {},
              ),
              const SizedBox(height: 8),
              V2Tabs<String>(
                key: const Key('v1_tabs'),
                value: 'a',
                items: const [
                  V2TabItem(value: 'a', label: 'Queue'),
                  V2TabItem(value: 'b', label: 'Lyrics'),
                ],
                onChanged: (_) {},
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: 240,
                child: V2TextField(
                  key: const Key('v1_input'),
                  focusNode: inputFocus,
                  hintText: 'Search',
                ),
              ),
            ],
          ),
        ),
      );

      // Focus button via keyboard
      btnFocus.requestFocus();
      await tester.pump();
      final btnPainter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(const Key('v1_btn')),
              matching: find.byWidgetPredicate(
                (w) => w is CustomPaint && w.foregroundPainter is V2ButtonChromePainter,
              ),
            ),
          )
          .foregroundPainter! as V2ButtonChromePainter;
      expect(btnPainter.showFocusInnerShadow, isTrue);
      expect(btnPainter.borderColor, isNull);
      final btnScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const Key('v1_btn')),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(btnScale.scale, V2MotionTokens.focusScale);

      // Focus chip
      chipFocus.requestFocus();
      await tester.pump();
      final chipPainter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(const Key('v1_chip')),
              matching: find.byWidgetPredicate(
                (w) => w is CustomPaint && w.foregroundPainter is V2ButtonChromePainter,
              ),
            ),
          )
          .foregroundPainter! as V2ButtonChromePainter;
      expect(chipPainter.showFocusInnerShadow, isTrue);
      final chipScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const Key('v1_chip')),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(chipScale.scale, V2MotionTokens.focusScale);

      // Focus V2TextField: no outer focus ring (ringColor == null), 0.985 sink + inner shadow
      inputFocus.requestFocus();
      await tester.pump();
      final inputWell = tester.widget<V2Surface>(
        find.descendant(
          of: find.byKey(const Key('v1_input')),
          matching: find.byType(V2Surface),
        ),
      );
      expect(inputWell.borderColor, isNull);
      expect(inputWell.borderWidth, 0.0);
      final inputScale = tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byKey(const Key('v1_input')),
          matching: find.byType(AnimatedScale),
        ),
      );
      expect(inputScale.scale, V2MotionTokens.focusScale);
      final inputChrome = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(const Key('v1_input')),
              matching: find.byWidgetPredicate(
                (w) => w is CustomPaint && w.foregroundPainter is V2ButtonChromePainter,
              ),
            ),
          )
          .foregroundPainter! as V2ButtonChromePainter;
      expect(inputChrome.showFocusInnerShadow, isTrue);
    });

    testWidgets('Light theme focus & raised controls use light tokens with no white glow', (
      tester,
    ) async {
      final btnFocus = FocusNode();
      addTearDown(btnFocus.dispose);
      late V2ThemeTokens lightTokens;

      await tester.pumpWidget(
        _wrapV2(
          Builder(
            builder: (context) {
              lightTokens = V2ThemeTokens.of(context);
              return V2Button(
                key: const Key('v1_light_btn'),
                label: 'Secondary',
                variant: V2ButtonVariant.secondary,
                focusNode: btnFocus,
                onPressed: () {},
              );
            },
          ),
          themeId: V2ThemeId.light,
        ),
      );

      btnFocus.requestFocus();
      await tester.pump();

      final painter = tester
          .widget<CustomPaint>(
            find.descendant(
              of: find.byKey(const Key('v1_light_btn')),
              matching: find.byWidgetPredicate(
                (w) => w is CustomPaint && w.foregroundPainter is V2ButtonChromePainter,
              ),
            ),
          )
          .foregroundPainter! as V2ButtonChromePainter;

      expect(painter.showFocusInnerShadow, isTrue);
      // No white inset highlight on light secondary buttons.
      expect(painter.topHighlight, isNull);
      // Inner rim is warm ink borderDefault, not white.
      expect(painter.focusInnerBorderColor, lightTokens.borderDefault);
      expect(painter.focusInnerBorderColor!.r, lessThan(0.5));
      // Focus shadow is derived from light elevation1 shadow color (not pure black).
      expect(
        painter.focusShadowColor!.toARGB32() & 0x00FFFFFF,
        lightTokens.elevation1.shadows.first.color.toARGB32() & 0x00FFFFFF,
      );
    });
  });

  group('V1 Item 2 — Play 44 button shadow/geometry & active toggles across all 5 themes', () {
    for (final themeId in V2ThemeId.values) {
      testWidgets(
        'Play button is 44px sand circle with Home board shadow, never covers prev/next, and active toggles use accentSubtle + accent in $themeId',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1280, 720));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          final engine = FakeAudioEngine();
          final queue = PlaybackQueue();
          final playback = PlaybackController(engine: engine, queue: queue);
          final shell = ShellController();
          final controller = PlayerBarController(
            playbackController: playback,
            onEnterMiniPlayer: () {},
            onOpenFullScreen: () {},
          );
          addTearDown(() async {
            controller.dispose();
            shell.dispose();
            await playback.dispose();
            await engine.dispose();
          });

          await engine.init();
          await playback.init();
          await playback.playQueue(const [
            AudioSource(
              'gallery://slow_tide.flac',
              extras: {'title': 'Slow Tide', 'artist': 'Lena Marwan'},
            ),
            AudioSource(
              'gallery://next.flac',
              extras: {'title': 'Next', 'artist': 'Lena Marwan'},
            ),
          ]);
          await controller.toggleShuffle();
          await playback.cycleRepeatMode();
          shell.toggleSidePanelTab(ShellSidePanelTab.lyrics);

          late V2ThemeTokens tokens;
          await tester.pumpWidget(
            _wrapV2(
              Builder(
                builder: (context) {
                  tokens = V2ThemeTokens.of(context);
                  return Align(
                    alignment: Alignment.bottomCenter,
                    child: SizedBox(
                      width: 1200,
                      child: V2PlayerBar(
                        controller: controller,
                        shellController: shell,
                      ),
                    ),
                  );
                },
              ),
              themeId: themeId,
            ),
          );
          await tester.pump();

          final playFinder = find.byKey(const Key('v2_player_play_pause_button'));
          final prevFinder = find.byKey(const Key('v2_player_prev_button'));
          final nextFinder = find.byKey(const Key('v2_player_next_button'));

          final playRect = tester.getRect(playFinder);
          final prevRect = tester.getRect(prevFinder);
          final nextRect = tester.getRect(nextFinder);

          // Exact 44x44 circle, never overlapping prev/next.
          expect(playRect.width, 44.0);
          expect(playRect.height, 44.0);
          expect(prevRect.right, lessThanOrEqualTo(playRect.left));
          expect(playRect.right, lessThanOrEqualTo(nextRect.left));

          // Fill sand + 2 board drop shadows (0 1px 2px, 0 6px 16px).
          final playContainer = tester.widget<Container>(
            find.descendant(
              of: playFinder,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is Container &&
                    w.decoration is BoxDecoration &&
                    (w.decoration! as BoxDecoration).color == tokens.accent,
              ),
            ),
          );
          final playDec = playContainer.decoration! as BoxDecoration;
          expect(playDec.borderRadius, BorderRadius.circular(22.0));
          expect(playDec.boxShadow, isNotNull);
          expect(playDec.boxShadow!.length, 2);
          expect(playDec.boxShadow![0].blurRadius, 2.0);
          expect(playDec.boxShadow![0].offset, const Offset(0.0, 1.0));
          expect(playDec.boxShadow![1].blurRadius, 16.0);
          expect(playDec.boxShadow![1].offset, const Offset(0.0, 6.0));

          // Active toggles: shuffle, repeat, lyrics (and verify queue & EQ when opened).
          for (final activeKey in const [
            Key('v2_player_shuffle_button'),
            Key('v2_player_repeat_button'),
            Key('v2_player_lyrics_button'),
          ]) {
            final container = tester.widget<Container>(
              find.descendant(
                of: find.byKey(activeKey),
                matching: find.byWidgetPredicate(
                  (w) => w is Container && w.decoration is BoxDecoration,
                ),
              ),
            );
            final dec = container.decoration! as BoxDecoration;
            expect(
              dec.color,
              tokens.accentSubtle,
              reason: '$activeKey active fill must be accentSubtle in $themeId',
            );
            expect(
              dec.boxShadow,
              anyOf(isNull, isEmpty),
              reason: '$activeKey active toggle must not be a raised square in $themeId',
            );
            final icon = tester.widget<Icon>(
              find.descendant(
                of: find.byKey(activeKey),
                matching: find.byType(Icon),
              ),
            );
            expect(
              icon.color,
              tokens.accent,
              reason: '$activeKey active icon must be sand (accent) in $themeId',
            );
          }

          // Switch side panel to queue & EQ and verify those active toggles too.
          shell.toggleSidePanelTab(ShellSidePanelTab.queue);
          await tester.pump();
          final queueDec = tester
              .widget<Container>(
                find.descendant(
                  of: find.byKey(const Key('v2_player_queue_button')),
                  matching: find.byWidgetPredicate(
                    (w) => w is Container && w.decoration is BoxDecoration,
                  ),
                ),
              )
              .decoration! as BoxDecoration;
          expect(queueDec.color, tokens.accentSubtle);
          expect(queueDec.boxShadow, anyOf(isNull, isEmpty));

          shell.toggleSidePanelTab(ShellSidePanelTab.eq);
          await tester.pump();
          final eqDec = tester
              .widget<Container>(
                find.descendant(
                  of: find.byKey(const Key('v2_player_eq_button')),
                  matching: find.byWidgetPredicate(
                    (w) => w is Container && w.decoration is BoxDecoration,
                  ),
                ),
              )
              .decoration! as BoxDecoration;
          expect(eqDec.color, tokens.accentSubtle);
          expect(eqDec.boxShadow, anyOf(isNull, isEmpty));
        },
      );
    }
  });

  group('V1 Item 3 — Segmented control & V2Tabs panel-tab well pattern', () {
    testWidgets('V2SegmentedControl and V2Tabs use inset well (no glass/specular) with 2px inset raised segment in dark and light themes', (
      tester,
    ) async {
      for (final themeId in const [V2ThemeId.defaultTheme, V2ThemeId.light]) {
        late V2ThemeTokens tokens;
        await tester.pumpWidget(
          _wrapV2(
            Builder(
              builder: (context) {
                tokens = V2ThemeTokens.of(context);
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    V2SegmentedControl<String>(
                      key: const Key('v1_seg'),
                      value: 'grid',
                      options: const [
                        V2SegmentedOption(value: 'grid', label: 'Grid'),
                        V2SegmentedOption(value: 'list', label: 'List'),
                      ],
                      onChanged: (_) {},
                    ),
                    const SizedBox(height: 12),
                    V2Tabs<String>(
                      key: const Key('v1_panel_tabs'),
                      value: 'queue',
                      items: const [
                        V2TabItem(value: 'queue', label: 'Queue'),
                        V2TabItem(value: 'lyrics', label: 'Lyrics'),
                        V2TabItem(value: 'eq', label: 'EQ'),
                      ],
                      onChanged: (_) {},
                    ),
                  ],
                );
              },
            ),
            themeId: themeId,
          ),
        );

        // V2Tabs reuses V2SegmentedControl.
        expect(
          find.descendant(
            of: find.byKey(const Key('v1_panel_tabs')),
            matching: find.byType(V2SegmentedControl<String>),
          ),
          findsOneWidget,
        );

        // No glass (BackdropFilter) anywhere in either control.
        expect(find.byType(BackdropFilter), findsNothing);

        // Well disables bottom specular edge.
        final well = tester.widget<V2Surface>(
          find.descendant(
            of: find.byKey(const Key('v1_seg')),
            matching: find.byType(V2Surface),
          ),
        );
        expect(well.kind, V2SurfaceKind.well);
        expect(well.showWellEdgeLight, isFalse);

        // Selected segment is inset 2px inside container and has raised elevation1 shadow.
        final wellRect = tester.getRect(find.byKey(const Key('v1_seg')));
        final expectedFill =
            themeId == V2ThemeId.light ? tokens.surface2 : tokens.surface3;
        expect(expectedFill, isNot(equals(tokens.well)));

        final selectedSegmentFinder = find.descendant(
          of: find.byKey(const Key('v1_seg')),
          matching: find.byWidgetPredicate(
            (w) =>
                w is Container &&
                w.decoration is BoxDecoration &&
                (w.decoration! as BoxDecoration).color == expectedFill,
          ),
        );
        expect(selectedSegmentFinder, findsOneWidget);
        final segRect = tester.getRect(selectedSegmentFinder);
        expect(segRect.left - wellRect.left, closeTo(2.0, 0.5));
        expect(segRect.top - wellRect.top, closeTo(2.0, 0.5));
        expect(wellRect.bottom - segRect.bottom, closeTo(2.0, 0.5));
        expect(segRect.right, lessThanOrEqualTo(wellRect.right - 2.0 + 0.5));

        final segDec =
            tester.widget<Container>(selectedSegmentFinder).decoration!
                as BoxDecoration;
        expect(segDec.boxShadow, equals(tokens.elevation1.shadows));
      }
    });
  });

  group('V1 Item 4 — Track & album rows reserved actions slot & full-bounds outline (LTR & RTL)', () {
    for (final dir in const [TextDirection.ltr, TextDirection.rtl]) {
      testWidgets(
        'V2TrackRow column x-positions match across rest, hover, and selected rows and outline spans full row bounds ($dir)',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1200, 500));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapV2(
              SizedBox(
                width: 1080,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const V2TrackTableHeader(
                      key: Key('v1_hdr'),
                      indexLabel: '#',
                      titleLabel: 'Title',
                      artistLabel: 'Artist',
                      albumLabel: 'Album',
                      qualityLabel: 'Quality',
                      durationLabel: 'Duration',
                      showQuality: true,
                    ),
                    V2TrackRow(
                      key: const Key('v1_row_rest'),
                      index: 1,
                      title: 'Row Rest',
                      artist: 'Artist A',
                      album: 'Album Alpha',
                      qualityLabel: 'FLAC 24/96',
                      showQuality: true,
                      durationLabel: '4:12',
                      onTap: () {},
                      actions: const SizedBox(width: 28, height: 28),
                    ),
                    V2TrackRow(
                      key: const Key('v1_row_hover'),
                      index: 2,
                      title: 'Row Hover',
                      artist: 'Artist B',
                      album: 'Album Beta',
                      qualityLabel: 'FLAC 24/96',
                      showQuality: true,
                      durationLabel: '3:50',
                      onTap: () {},
                      actions: const SizedBox(width: 28, height: 28),
                    ),
                    V2TrackRow(
                      key: const Key('v1_row_selected'),
                      index: 3,
                      title: 'Row Selected',
                      artist: 'Artist C',
                      album: 'Album Gamma',
                      qualityLabel: 'FLAC 24/96',
                      showQuality: true,
                      durationLabel: '5:01',
                      selected: true,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
              direction: dir,
              language: dir == TextDirection.rtl ? 'ar' : 'en',
            ),
          );

          // Hover row 2.
          final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
          await gesture.addPointer(location: Offset.zero);
          addTearDown(gesture.removePointer);
          await gesture.moveTo(tester.getCenter(find.byKey(const Key('v1_row_hover'))));
          await tester.pump();

          double colX(Key rowKey, String text) {
            final r = tester.getRect(
              find.descendant(of: find.byKey(rowKey), matching: find.text(text)),
            );
            return dir == TextDirection.ltr ? r.left : r.right;
          }

          // Title, Album, Quality, Duration edges align across rest, hover, and selected.
          expect(colX(const Key('v1_row_rest'), 'Row Rest'),
              closeTo(colX(const Key('v1_row_hover'), 'Row Hover'), 0.5));
          expect(colX(const Key('v1_row_rest'), 'Row Rest'),
              closeTo(colX(const Key('v1_row_selected'), 'Row Selected'), 0.5));
          expect(colX(const Key('v1_row_rest'), 'Album Alpha'),
              closeTo(colX(const Key('v1_row_hover'), 'Album Beta'), 0.5));
          expect(colX(const Key('v1_row_rest'), 'Album Alpha'),
              closeTo(colX(const Key('v1_row_selected'), 'Album Gamma'), 0.5));
          expect(colX(const Key('v1_row_rest'), 'FLAC 24/96'),
              closeTo(colX(const Key('v1_row_hover'), 'FLAC 24/96'), 0.5));
          expect(colX(const Key('v1_row_rest'), 'FLAC 24/96'),
              closeTo(colX(const Key('v1_row_selected'), 'FLAC 24/96'), 0.5));

          // Selected row outline paints on full row bounds (not inset by 12px padding).
          final selectedRowRect =
              tester.getRect(find.byKey(const Key('v1_row_selected')));
          final outlinePaintRect = tester.getRect(
            find.descendant(
              of: find.byKey(const Key('v1_row_selected')),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is CustomPaint &&
                    w.foregroundPainter is V2ButtonChromePainter &&
                    (w.foregroundPainter! as V2ButtonChromePainter).borderWidth > 0,
              ),
            ),
          );
          expect(outlinePaintRect.left, closeTo(selectedRowRect.left, 0.5));
          expect(outlinePaintRect.right, closeTo(selectedRowRect.right, 0.5));
          final indexRect = tester.getRect(
            find.descendant(
              of: find.byKey(const Key('v1_row_selected')),
              matching: find.text(dir == TextDirection.rtl ? '٣' : '3'),
            ),
          );
          if (dir == TextDirection.ltr) {
            expect(indexRect.left, greaterThanOrEqualTo(outlinePaintRect.left + V2Space.s3 - 0.5));
          } else {
            expect(indexRect.right, lessThanOrEqualTo(outlinePaintRect.right - V2Space.s3 + 0.5));
          }
        },
      );

      testWidgets(
        'V2AlbumListRow column x-positions match across rest, hover, and selected rows and outline spans full row bounds ($dir)',
        (tester) async {
          await tester.binding.setSurfaceSize(const Size(1200, 500));
          addTearDown(() => tester.binding.setSurfaceSize(null));

          await tester.pumpWidget(
            _wrapV2(
              SizedBox(
                width: 1080,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    V2AlbumListRow(
                      key: const Key('v1_alb_rest'),
                      title: 'Salt & Cedar',
                      artist: 'Lena Marwan',
                      yearLabel: '2023',
                      tracksLabel: '8 tracks',
                      qualityLabel: 'FLAC 24/96',
                      durationLabel: '32 min',
                      onTap: () {},
                      onMorePressed: () {},
                    ),
                    V2AlbumListRow(
                      key: const Key('v1_alb_hover'),
                      title: 'Harbour Notes',
                      artist: 'Sami Haddad',
                      yearLabel: '2022',
                      tracksLabel: '10 tracks',
                      qualityLabel: 'FLAC 16/44',
                      durationLabel: '41 min',
                      onTap: () {},
                      onMorePressed: () {},
                    ),
                    V2AlbumListRow(
                      key: const Key('v1_alb_selected'),
                      title: 'Evening Glass',
                      artist: 'Nadia Karim',
                      yearLabel: '2024',
                      tracksLabel: '6 tracks',
                      qualityLabel: 'ALAC 24/48',
                      durationLabel: '28 min',
                      selected: true,
                      onTap: () {},
                    ),
                  ],
                ),
              ),
              direction: dir,
              language: dir == TextDirection.rtl ? 'ar' : 'en',
            ),
          );

          final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
          await gesture.addPointer(location: Offset.zero);
          addTearDown(gesture.removePointer);
          await gesture.moveTo(tester.getCenter(find.byKey(const Key('v1_alb_hover'))));
          await tester.pump();

          double colX(Key rowKey, String text) {
            final r = tester.getRect(
              find.descendant(of: find.byKey(rowKey), matching: find.text(text)),
            );
            return dir == TextDirection.ltr ? r.left : r.right;
          }

          expect(colX(const Key('v1_alb_rest'), 'Lena Marwan'),
              closeTo(colX(const Key('v1_alb_hover'), 'Sami Haddad'), 0.5));
          expect(colX(const Key('v1_alb_rest'), 'Lena Marwan'),
              closeTo(colX(const Key('v1_alb_selected'), 'Nadia Karim'), 0.5));
          expect(colX(const Key('v1_alb_rest'), '2023'),
              closeTo(colX(const Key('v1_alb_hover'), '2022'), 0.5));
          expect(colX(const Key('v1_alb_rest'), '2023'),
              closeTo(colX(const Key('v1_alb_selected'), '2024'), 0.5));

          final selectedRowRect =
              tester.getRect(find.byKey(const Key('v1_alb_selected')));
          final outlinePaintRect = tester.getRect(
            find.descendant(
              of: find.byKey(const Key('v1_alb_selected')),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is CustomPaint &&
                    w.foregroundPainter is V2ButtonChromePainter &&
                    (w.foregroundPainter! as V2ButtonChromePainter).borderWidth > 0,
              ),
            ),
          );
          expect(outlinePaintRect.left, closeTo(selectedRowRect.left, 0.5));
          expect(outlinePaintRect.right, closeTo(selectedRowRect.right, 0.5));
        },
      );
    }
  });

  group('V1 Item 5 — V2Chip count width without clipping (EN, AR, Arabic-Indic, long counts)', () {
    testWidgets('V2Chip border surrounds full padded width including counts in LTR and RTL', (
      tester,
    ) async {
      for (final (lang, dir, label1, count1, label2, count2) in const [
        ('en', TextDirection.ltr, 'All', 178, 'Lossless', 64),
        ('ar', TextDirection.rtl, 'الكل', 178, 'بلا فقدان', 64),
        ('en', TextDirection.ltr, 'Tracks', 123456, 'FLAC', 9999),
      ]) {
        await tester.pumpWidget(
          _wrapV2(
            Wrap(
              spacing: 8,
              children: [
                V2Chip(
                  key: const Key('v1_chip_1'),
                  label: label1,
                  count: count1,
                  selected: true,
                  onPressed: () {},
                ),
                V2Chip(
                  key: const Key('v1_chip_2'),
                  label: label2,
                  count: count2,
                  onPressed: () {},
                ),
              ],
            ),
            language: lang,
            direction: dir,
          ),
        );
        expect(tester.takeException(), isNull);

        for (final key in const [Key('v1_chip_1'), Key('v1_chip_2')]) {
          final chipRect = tester.getRect(find.byKey(key));
          final paintRect = tester.getRect(
            find.descendant(
              of: find.byKey(key),
              matching: find.byWidgetPredicate(
                (w) =>
                    w is CustomPaint &&
                    w.foregroundPainter is V2ButtonChromePainter,
              ),
            ),
          );
          // Border must wrap the full chip, not the inner unpadded text row.
          expect(paintRect.left, closeTo(chipRect.left, 0.5));
          expect(paintRect.right, closeTo(chipRect.right, 0.5));

          // Both text widgets (label and count) sit cleanly inside the border
          // with horizontal padding on both sides.
          final textWidgets = find.descendant(
            of: find.byKey(key),
            matching: find.byType(Text),
          );
          expect(textWidgets, findsNWidgets(2));
          for (var i = 0; i < 2; i++) {
            final textRect = tester.getRect(textWidgets.at(i));
            expect(textRect.left, greaterThanOrEqualTo(paintRect.left + V2Space.s3 - 0.5));
            expect(textRect.right, lessThanOrEqualTo(paintRect.right - V2Space.s3 + 0.5));
          }
        }
      }
    });
  });

  group('V1 Item 6 — Sidebar scrollable middle, pinned top/bottom, heights 600/700/900, compact parity', () {
    const expectedScrollableKeys = [
      Key('v2_sidebar_albums'),
      Key('v2_sidebar_artists'),
      Key('v2_sidebar_tracks'),
      Key('v2_sidebar_stats'),
      Key('v2_sidebar_playlists'),
      Key('v2_sidebar_favorites'),
      Key('v2_sidebar_recent'),
      Key('v2_sidebar_audio_lab'),
      Key('v2_sidebar_last_fm'),
    ];

    for (final height in const [600.0, 700.0, 900.0]) {
      for (final isCompact in const [false, true]) {
        for (final lang in const ['en', 'ar']) {
          testWidgets(
            'Sidebar h=$height compact=$isCompact lang=$lang pins top/bottom, scrolls middle with fade, reaches all destinations',
            (tester) async {
              await tester.binding.setSurfaceSize(Size(1000, height));
              addTearDown(() => tester.binding.setSurfaceSize(null));

              final selected = <ShellDestination>[];
              await tester.pumpWidget(
                _wrapV2(
                  SizedBox(
                    height: height - 64.0,
                    child: V2Sidebar(
                      currentDestination: ShellDestination.home,
                      isCompact: isCompact,
                      onSelectDestination: selected.add,
                      onToggleCompact: () {},
                    ),
                  ),
                  language: lang,
                ),
              );
              await tester.pump();
              expect(tester.takeException(), isNull);

              // Brand + Home pinned outside SingleChildScrollView.
              final scrollFinder = find.byKey(const Key('v2_sidebar_scroll'));
              expect(scrollFinder, findsOneWidget);
              expect(find.byKey(const Key('v2_sidebar_bottom_fade')), findsOneWidget);
              expect(
                find.descendant(
                  of: scrollFinder,
                  matching: find.byKey(const Key('v2_sidebar_home')),
                ),
                findsNothing,
              );
              expect(find.byKey(const Key('v2_sidebar_home')), findsOneWidget);

              // Folders + Settings pinned at bottom outside SingleChildScrollView.
              expect(
                find.descendant(
                  of: scrollFinder,
                  matching: find.byKey(const Key('v2_sidebar_folders')),
                ),
                findsNothing,
              );
              expect(
                find.descendant(
                  of: scrollFinder,
                  matching: find.byKey(const Key('v2_sidebar_settings')),
                ),
                findsNothing,
              );
              expect(find.byKey(const Key('v2_sidebar_folders')), findsOneWidget);
              expect(find.byKey(const Key('v2_sidebar_settings')), findsOneWidget);

              // Same items in same order in both expanded and compact modes.
              double prevY = -1.0;
              for (final key in expectedScrollableKeys) {
                final finder = find.byKey(key);
                expect(finder, findsOneWidget);
                final y = tester.getTopLeft(finder).dy;
                expect(y, greaterThan(prevY));
                prevY = y;
              }

              // Same 3 section groups exist in both expanded and compact.
              expect(find.byKey(const ValueKey('v2_sidebar_section_library')), findsOneWidget);
              expect(find.byKey(const ValueKey('v2_sidebar_section_yours')), findsOneWidget);
              expect(find.byKey(const ValueKey('v2_sidebar_section_tools')), findsOneWidget);

              // Scroll to bottom-most scrollable destination (Audio Lab) & verify tappable.
              await tester.ensureVisible(find.byKey(const Key('v2_sidebar_audio_lab')));
              await tester.pump();
              await tester.tap(find.byKey(const Key('v2_sidebar_audio_lab')));
              await tester.pump();
              expect(selected, contains(ShellDestination.audioLab));

              // Pinned Folders & Settings are immediately tappable without scrolling.
              await tester.tap(find.byKey(const Key('v2_sidebar_folders')));
              await tester.tap(find.byKey(const Key('v2_sidebar_settings')));
              await tester.pump();
              expect(selected, contains(ShellDestination.folders));
              expect(selected, contains(ShellDestination.settings));
            },
          );
        }
      }
    }

    testWidgets('Sidebar uses board section padding (20/8) at height >= 700 and compact variant (12/4) at height 600', (
      tester,
    ) async {
      EdgeInsetsDirectional readLibraryLabelPadding() {
        final section = find.byKey(const ValueKey('v2_sidebar_section_library'));
        final paddingWidget = tester.widget<Padding>(
          find.descendant(
            of: section,
            matching: find.byWidgetPredicate(
              (w) => w is Padding && w.child is Text,
            ),
          ),
        );
        return paddingWidget.padding as EdgeInsetsDirectional;
      }

      // Height 900 -> board numbers (top 20, bottom 8).
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        _wrapV2(
          SizedBox(
            height: 800,
            child: V2Sidebar(
              currentDestination: ShellDestination.home,
              isCompact: false,
              onSelectDestination: (_) {},
              onToggleCompact: () {},
            ),
          ),
        ),
      );
      final boardPad = readLibraryLabelPadding();
      expect(boardPad.top, 20.0);
      expect(boardPad.bottom, 8.0);

      // Height 600 -> compact variant (top 12, bottom 4).
      await tester.binding.setSurfaceSize(const Size(1000, 600));
      await tester.pumpWidget(
        _wrapV2(
          SizedBox(
            height: 536,
            child: V2Sidebar(
              currentDestination: ShellDestination.home,
              isCompact: false,
              onSelectDestination: (_) {},
              onToggleCompact: () {},
            ),
          ),
        ),
      );
      final compactPad = readLibraryLabelPadding();
      expect(compactPad.top, 12.0);
      expect(compactPad.bottom, 4.0);
    });
  });

  group('V1 Item 7 — Lyrics wrapping, signed-distance opacity/blur, scroll, meta strip & notFound copy', () {
    test('resolveV2LyricsDistanceStyle matches RightPanel.dc.html opacity and blur curve', () {
      expect(resolveV2LyricsDistanceStyle(-3), (0.40, 1.2));
      expect(resolveV2LyricsDistanceStyle(-2), (0.40, 1.2));
      expect(resolveV2LyricsDistanceStyle(-1), (0.55, 0.8));
      expect(resolveV2LyricsDistanceStyle(0), (1.0, 0.0));
      expect(resolveV2LyricsDistanceStyle(1), (0.50, 0.8));
      expect(resolveV2LyricsDistanceStyle(2), (0.30, 1.6));
      expect(resolveV2LyricsDistanceStyle(3), (0.20, 2.2));
      expect(resolveV2LyricsDistanceStyle(5), (0.20, 2.2));
    });

    for (final width in const [320.0, 360.0]) {
      for (final lang in const ['en', 'ar']) {
        testWidgets(
          'Long lyric line wraps inside panel width $width ($lang) with zero horizontal clipping and no chip overlap with tabs',
          (tester) async {
            await tester.binding.setSurfaceSize(const Size(1280, 720));
            addTearDown(() => tester.binding.setSurfaceSize(null));

            final longLine = lang == 'ar'
                ? 'هذا سطر طويل جداً من كلمات الأغنية يجب أن يلتف بنعومة داخل عرض اللوحة الجانبية دون أي قص أفقي إطلاقاً'
                : 'This is a very long lyric line that must wrap cleanly inside the right side panel width without any horizontal clipping whatsoever';

            final doc = LyricsDocument(
              kind: LyricsKind.synced,
              source: LyricsSourceOrigin.local,
              hasWordTiming: false,
              lines: [
                const LyricsLine(startMs: 0, text: 'Line zero past far'),
                const LyricsLine(startMs: 2000, text: 'Line one past near'),
                LyricsLine(startMs: 4000, text: longLine),
                const LyricsLine(startMs: 8000, text: 'Line three future near'),
                const LyricsLine(startMs: 12000, text: 'Line four future mid'),
                const LyricsLine(startMs: 16000, text: 'Line five future far'),
              ],
            );

            final engine = FakeAudioEngine();
            final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
            final settings = GallerySettingsStore(
              initialSettings: AppSettings(language: lang, arabicNumerals: lang == 'ar'),
            );
            final offsets = GalleryLyricsOffsetStore();
            await offsets.setOffset('gallery://long.flac', 300);
            final lyricsCtrl = LyricsController(
              playbackController: playback,
              repository: _FixedLyricsRepository(LyricsResultFound(doc)),
              settingsStore: settings,
              offsetStore: offsets,
            );
            final panelLyrics = LyricsPanelController(
              lyricsController: lyricsCtrl,
              playbackController: playback,
              settingsStore: settings,
            );
            final eqStore = GalleryEqStore();
            final eqCtrl = EqController(engine: engine, store: eqStore);
            final eqPanel = EqPanelController(eqController: eqCtrl, settingsStore: settings);
            final queuePanel = QueuePanelController(playbackController: playback);
            final shell = ShellController();
            shell.toggleSidePanelTab(ShellSidePanelTab.lyrics);

            addTearDown(() async {
              shell.dispose();
              queuePanel.dispose();
              eqPanel.dispose();
              eqCtrl.dispose();
              eqStore.dispose();
              panelLyrics.dispose();
              lyricsCtrl.dispose();
              offsets.dispose();
              settings.dispose();
              await playback.dispose();
              await engine.dispose();
            });

            await engine.init();
            await playback.init();
            await playback.playQueue(const [
              AudioSource('gallery://long.flac', extras: {'title': 'Long', 'artist': 'Artist'}),
            ]);
            await playback.seek(const Duration(seconds: 5));

            await tester.pumpWidget(
              _wrapV2(
                SizedBox(
                  key: const Key('v1_panel_box'),
                  width: width,
                  height: 600,
                  child: V2SidePanel(
                    shellController: shell,
                    queueController: queuePanel,
                    lyricsController: panelLyrics,
                    eqController: eqPanel,
                    width: width,
                  ),
                ),
                language: lang,
              ),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);

            // Long line wrapped to multiple lines and stays strictly within panel bounds.
            final panelRect = tester.getRect(find.byKey(const Key('v1_panel_box')));
            final lineFinder = find.text(longLine);
            expect(lineFinder, findsOneWidget);
            final lineRect = tester.getRect(lineFinder);
            expect(lineRect.left, greaterThanOrEqualTo(panelRect.left + V2Space.s3));
            expect(lineRect.right, lessThanOrEqualTo(panelRect.right - V2Space.s3));
            expect(lineRect.height, greaterThan(30.0)); // wrapped (> 1 line of 28px)

            // Non-active lines have ImageFiltered blur; active line is at opacity 1.0.
            expect(find.byType(ImageFiltered), findsWidgets);

            // Meta strip (source + offset) is strictly below the tab switcher.
            final tabsRect = tester.getRect(find.byKey(const Key('v2_side_panel_tabs')));
            final metaRect = tester.getRect(find.byKey(const Key('v2_lyrics_meta_strip')));
            expect(metaRect.top, greaterThanOrEqualTo(tabsRect.bottom));
          },
        );
      }
    }

    testWidgets('Lyrics notFound state does not display contradictory lyrics.notSynced copy', (
      tester,
    ) async {
      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final settings = GallerySettingsStore();
      final offsets = GalleryLyricsOffsetStore();
      final lyricsCtrl = LyricsController(
        playbackController: playback,
        repository: _FixedLyricsRepository(const LyricsResultNotFound()),
        settingsStore: settings,
        offsetStore: offsets,
      );
      final panelLyrics = LyricsPanelController(
        lyricsController: lyricsCtrl,
        playbackController: playback,
        settingsStore: settings,
      );
      addTearDown(() async {
        panelLyrics.dispose();
        lyricsCtrl.dispose();
        offsets.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      await engine.init();
      await playback.init();
      await playback.playQueue(const [
        AudioSource('gallery://missing.flac', extras: {'title': 'Missing', 'artist': 'Artist'}),
      ]);

      await tester.pumpWidget(
        _wrapV2(
          SizedBox(
            width: 340,
            height: 500,
            child: V2LyricsPanelTab(controller: panelLyrics),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.t('lyrics.state.notFound', language: 'en')), findsOneWidget);
      expect(find.text(AppStrings.t('lyrics.notSynced', language: 'en')), findsNothing);
    });
  });

  group('V1 Item 8 — EQ panel tab scrolls down to height 560 with fade mask', () {
    testWidgets('EQ preamp, reset, and disable-all controls are reachable by scrolling at height 560', (
      tester,
    ) async {
      final engine = FakeAudioEngine();
      final eqStore = GalleryEqStore();
      final eqCtrl = EqController(engine: engine, store: eqStore);
      final settings = GallerySettingsStore();
      final eqPanel = EqPanelController(eqController: eqCtrl, settingsStore: settings);
      addTearDown(() async {
        eqPanel.dispose();
        eqCtrl.dispose();
        eqStore.dispose();
        settings.dispose();
        await engine.dispose();
      });
      await engine.init();
      await eqCtrl.setEnabled(true);
      await eqCtrl.setBand(0, 3.0);

      await tester.pumpWidget(
        _wrapV2(
          SizedBox(
            width: 340,
            height: 440, // body height inside a 560px panel
            child: V2EqPanelTab(controller: eqPanel),
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);

      expect(find.byKey(const Key('v2_eq_fade_mask')), findsOneWidget);

      await tester.scrollUntilVisible(
        find.byKey(const Key('v2_eq_reset_button')),
        120,
        scrollable: find.descendant(
          of: find.byKey(const Key('v2_eq_panel_body')),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pump();
      expect(find.byKey(const Key('v2_eq_preamp_slider')), findsOneWidget);
      expect(find.byKey(const Key('v2_eq_reset_button')), findsOneWidget);
      expect(find.byKey(const Key('v2_eq_disable_all_button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('v2_eq_reset_button')));
      await tester.pump(const Duration(milliseconds: 500));
      expect(eqCtrl.gains[0], 0.0);
    });
  });

  group('V1 Item 9 — Mini-player button enabled in gallery, 40% opacity only when disabled', () {
    testWidgets('Mini-player button is enabled (full opacity) in V2ShellGallery and 40% when callback is null', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      // 1. In V2ShellGallery: mini-player button is enabled -> no 0.40 disabled Opacity wrapper.
      await tester.pumpWidget(
        const V2GalleryHost(
          child: MaterialApp(
            home: V2ShellGallery(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final galleryMiniBtn = find.byKey(const Key('v2_player_mini_player_button'));
      expect(galleryMiniBtn, findsOneWidget);
      expect(
        find.descendant(
          of: galleryMiniBtn,
          matching: find.byWidgetPredicate(
            (w) => w is Opacity && w.opacity == V2ComponentTokens.disabledOpacity,
          ),
        ),
        findsNothing,
      );

      // 2. In V2PlayerBar with onEnterMiniPlayer == null: truly disabled -> 0.40 opacity.
      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final shell = ShellController();
      final disabledCtrl = PlayerBarController(
        playbackController: playback,
        onEnterMiniPlayer: null,
      );
      addTearDown(() async {
        disabledCtrl.dispose();
        shell.dispose();
        await playback.dispose();
        await engine.dispose();
      });
      await engine.init();
      await playback.init();

      await tester.pumpWidget(
        _wrapV2(
          SizedBox(
            width: 1200,
            child: V2PlayerBar(
              controller: disabledCtrl,
              shellController: shell,
            ),
          ),
        ),
      );
      await tester.pump();

      final disabledMiniBtn = find.byKey(const Key('v2_player_mini_player_button'));
      expect(
        find.descendant(
          of: disabledMiniBtn,
          matching: find.byWidgetPredicate(
            (w) => w is Opacity && w.opacity == V2ComponentTokens.disabledOpacity,
          ),
        ),
        findsOneWidget,
      );
    });
  });

  group('V1 Item 10 — Gallery frame presets on V2ShellGallery', () {
    testWidgets('Frame presets 1440x900, 1280x720, 1000x600, and Fill window apply cleanly to V2ShellGallery', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1440, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        const V2GalleryApp(initialGalleryId: 'shell'),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(tester.takeException(), isNull);

      expect(find.byKey(const Key('v2_gallery_frame_switcher')), findsOneWidget);

      // Default preset: 1440x900
      SizedBox readFrameBox() =>
          tester.widget<SizedBox>(find.byKey(const Key('v2_gallery_shell_frame')));
      expect(readFrameBox().width, 1440.0);
      expect(readFrameBox().height, 900.0);

      // Switch to 1280x720
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('v2_gallery_frame_switcher')),
          matching: find.text('1280×720'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(readFrameBox().width, 1280.0);
      expect(readFrameBox().height, 720.0);

      // Switch to 1000x600
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('v2_gallery_frame_switcher')),
          matching: find.text('1000×600'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(readFrameBox().width, 1000.0);
      expect(readFrameBox().height, 600.0);

      // Switch to Fill window
      await tester.tap(
        find.descendant(
          of: find.byKey(const Key('v2_gallery_frame_switcher')),
          matching: find.text('Fill window'),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.byKey(const Key('v2_gallery_shell_frame')), findsNothing);
      expect(find.byKey(const Key('v2_gallery_shell_frame_fill')), findsOneWidget);
    });
  });
}

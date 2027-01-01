import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/home/home_presentation_controller.dart';
import 'package:aestheticy/features/home/home_presentation_state.dart';
import 'package:aestheticy/features/session/saved_session.dart';
import 'package:aestheticy/features/session/session_store.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/library/library_data_cache.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/components/v2_album_card.dart';
import 'package:aestheticy/ui_v2/components/v2_playlist_card.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/patterns/v2_empty_error.dart';
import 'package:aestheticy/ui_v2/screens/home/v2_home_screen.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

import '../../../library/fake_library_repository.dart';

class _WidgetHomeRepo extends FakeLibraryRepository {
  bool failRediscover = false;
  bool failAll = false;

  _WidgetHomeRepo({super.clock});

  @override
  Future<List<AlbumSummary>> recentAlbumsPlayed({int limit = 8}) async {
    if (failAll) throw StateError('boom');
    return super.recentAlbumsPlayed(limit: limit);
  }

  @override
  Future<List<AlbumSummary>> recentlyAddedAlbums({int limit = 8}) async {
    if (failAll) throw StateError('boom');
    return super.recentlyAddedAlbums(limit: limit);
  }

  @override
  Future<List<Track>> forgottenFavorites({
    required Duration olderThan,
    int limit = 8,
    DateTime? now,
  }) async {
    if (failAll || failRediscover) throw StateError('boom');
    return super.forgottenFavorites(
      olderThan: olderThan,
      limit: limit,
      now: now,
    );
  }

  @override
  Future<List<SmartPlaylist>> listSmartPlaylists({
    bool includeHidden = false,
  }) async {
    if (failAll) throw StateError('boom');
    return super.listSmartPlaylists(includeHidden: includeHidden);
  }
}

Widget _wrapHome({
  required Widget child,
  required SettingsStore settingsStore,
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  String language = 'en',
}) {
  final isAr = language == 'ar';
  final theme = buildV2Theme(
    themeId: themeId,
    language: language,
    hue: themeId.isDynamic ? V2DynamicThemeTokens.songSampleTealHue : null,
  );
  return SettingsScope(
    store: settingsStore,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Directionality(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        child: GlassScope(
          controller: GlassController(
            quality: GlassQuality.full,
            reduceMotion: true,
          ),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(24.0),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  group('V2HomeScreen widget tests', () {
    late DateTime fakeNow;
    late _WidgetHomeRepo repo;
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late LibraryDataCache dataCache;
    late SettingsStore settingsStore;

    setUp(() async {
      GlassBlurBudget.instance.resetForTesting();
      fakeNow = DateTime(2026, 12, 25, 19, 30);
      repo = _WidgetHomeRepo(clock: () => fakeNow);
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      dataCache = LibraryDataCache(repository: repo);
      settingsStore = SettingsStore(
        initialSettings: const AppSettings(
          language: 'en',
          userName: 'Mido',
          resumeSession: true,
        ),
      );
    });

    tearDown(() async {
      await settingsStore.flush();
      settingsStore.dispose();
      dataCache.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    Future<void> seedLibrary() async {
      await repo.addFolder('fake://music');
      final tracks = [
        Track(
          folderId: 1,
          path: 'fake://music/slow_tide.flac',
          title: 'Slow Tide',
          artist: 'Lena Marwan',
          albumArtist: 'Lena Marwan',
          album: 'Salt & Cedar',
          durationMs: 252000,
          mtimeMs: 1000,
          sizeBytes: 10000,
          addedAt: DateTime.utc(2026, 12, 23),
        ),
        Track(
          folderId: 1,
          path: 'fake://music/paper_sun.flac',
          title: 'Paper Sun',
          artist: 'Sami Rahal',
          albumArtist: 'Sami Rahal',
          album: 'Low Tide Radio',
          durationMs: 245000,
          mtimeMs: 1000,
          sizeBytes: 10000,
          addedAt: DateTime.utc(2026, 12, 21),
        ),
        Track(
          folderId: 1,
          path: 'fake://music/night_ferries.flac',
          title: 'Night Ferries',
          artist: 'Elias & Noor',
          albumArtist: 'Elias & Noor',
          album: 'Quiet Gardens',
          durationMs: 311000,
          mtimeMs: 1000,
          sizeBytes: 10000,
          addedAt: DateTime.utc(2026, 1, 10),
        ),
      ];
      await repo.upsertTracks(tracks);
      await repo.insertPlayEvent(
        PlayEvent(
          uri: tracks[0].path,
          startedAt: DateTime.utc(2026, 12, 24, 18),
          listenedMs: 200000,
          counted: true,
          completed: true,
        ),
      );
      await repo.insertPlayEvent(
        PlayEvent(
          uri: tracks[1].path,
          startedAt: DateTime.utc(2026, 12, 24, 16),
          listenedMs: 200000,
          counted: true,
          completed: true,
        ),
      );
      await repo.setFavorite(tracks[2].path, true);
      await repo.insertPlayEvent(
        PlayEvent(
          uri: tracks[2].path,
          startedAt: DateTime.utc(2026, 2, 10, 12),
          listenedMs: 240000,
          counted: true,
          completed: true,
        ),
      );
      await repo.ensureBuiltInSmartPlaylists();
    }

    SavedSession makeSavedSession() => const SavedSession(
          queue: [
            SavedSessionItem(
              entryId: 1,
              uri: 'fake://music/slow_tide.flac',
              extras: {
                'title': 'Slow Tide',
                'artist': 'Lena Marwan',
                'album': 'Salt & Cedar',
                'durationMs': '252000',
              },
            ),
            SavedSessionItem(
              entryId: 2,
              uri: 'fake://music/paper_sun.flac',
              extras: {
                'title': 'Paper Sun',
                'artist': 'Sami Rahal',
                'durationMs': '245000',
              },
            ),
            SavedSessionItem(
              entryId: 3,
              uri: 'fake://music/night_ferries.flac',
              extras: {
                'title': 'Night Ferries',
                'artist': 'Elias & Noor',
                'durationMs': '311000',
              },
            ),
          ],
          currentIndex: 0,
          currentEntryId: 1,
          currentUri: 'fake://music/slow_tide.flac',
          positionMs: 108000,
        );

    testWidgets(
      'renders greeting, Continue listening hero with Up Next, all 4 P3 card rows, See all navigation, and Resume action',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedLibrary();
        final sessionStore = SessionStore(initialSession: makeSavedSession());
        addTearDown(sessionStore.dispose);

        final navigated = <ShellDestination>[];
        final openedAlbums = <String>[];

        final ctrl = HomePresentationController(
          repository: repo,
          playbackController: playback,
          dataCache: dataCache,
          settingsStore: settingsStore,
          sessionStore: sessionStore,
          clock: () => fakeNow,
          fileExistsChecker: (_) async => true,
          shuffleRandom: math.Random(1),
          autoRefresh: false,
        );
        addTearDown(ctrl.dispose);
        await ctrl.refresh();

        await tester.pumpWidget(
          _wrapHome(
            settingsStore: settingsStore,
            child: V2HomeScreen(
              controller: ctrl,
              onNavigate: navigated.add,
              onOpenAlbum: (id, _) => openedAlbums.add(id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('FRIDAY, 25 DECEMBER'), findsOneWidget);
        expect(find.text('Good evening, Mido'), findsOneWidget);
        expect(find.byKey(const Key('v2_home_hero_resume')), findsOneWidget);
        expect(find.byKey(const Key('v2_home_hero_up_next')), findsOneWidget);
        expect(find.text('1:48 / 4:12'), findsOneWidget);
        expect(find.byKey(const Key('v2_home_bottom_fade')), findsOneWidget);

        // Sections built with P3 cards
        expect(find.byKey(const Key('v2_home_section_jumpBackIn')), findsOneWidget);
        expect(find.byKey(const Key('v2_home_section_recentlyAdded')), findsOneWidget);
        expect(find.byKey(const Key('v2_home_section_rediscover')), findsOneWidget);
        expect(find.byKey(const Key('v2_home_section_smartPlaylists')), findsOneWidget);
        expect(find.byType(V2AlbumCard), findsWidgets);
        expect(find.byType(V2PlaylistCard), findsWidgets);

        // "See all" calls navigation callback
        await tester.tap(find.byKey(const Key('v2_home_see_all_recentlyAdded')));
        await tester.pump();
        expect(navigated, [ShellDestination.albums]);

        // Resume restores saved session and switches hero to nowPlaying
        await tester.tap(find.byKey(const Key('v2_home_hero_resume_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_hero_nowPlaying')), findsOneWidget);
        expect(playback.currentState, PlaybackState.playing);

        // Hiding a section via settings removes it cleanly
        ctrl.setSectionVisible(HomeSectionId.rediscover, false);
        await settingsStore.flush();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_section_rediscover')), findsNothing);
      },
    );

    testWidgets(
      'renders loading skeletons, empty state, partial inline error, and full error states',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        // 1. Loading skeletons before refresh completes
        final ctrl = HomePresentationController(
          repository: repo,
          playbackController: playback,
          dataCache: dataCache,
          settingsStore: settingsStore,
          clock: () => fakeNow,
          autoRefresh: false,
        );
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          _wrapHome(
            settingsStore: settingsStore,
            child: V2HomeScreen(
              controller: ctrl,
              onNavigate: (_) {},
            ),
          ),
        );
        await tester.pump();
        expect(find.byType(V2SkeletonBlock), findsWidgets);

        // 2. Empty library -> P2b V2EmptyState
        await ctrl.refresh();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_empty_state')), findsOneWidget);
        expect(find.byType(V2EmptyState), findsOneWidget);

        // 3. Partial section error -> P2b V2ErrorState.inline for failing row
        await seedLibrary();
        repo.failRediscover = true;
        await ctrl.refresh();
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('v2_home_section_error_rediscover')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('v2_home_section_recentlyAdded')),
          findsOneWidget,
        );

        // 4. Total error -> P2b page V2ErrorState with Retry
        repo.failAll = true;
        await ctrl.refresh();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_full_error')), findsOneWidget);

        // Retry recovers
        repo.failAll = false;
        repo.failRediscover = false;
        await tester.tap(find.text(AppStrings.t('common.retry', language: 'en')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_full_error')), findsNothing);
        expect(find.byKey(const Key('v2_home_section_jumpBackIn')), findsOneWidget);
      },
    );

    testWidgets(
      'keyboard arrow keys move focus across cards in a row and Enter activates card',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedLibrary();
        final openedAlbums = <String>[];

        final ctrl = HomePresentationController(
          repository: repo,
          playbackController: playback,
          dataCache: dataCache,
          settingsStore: settingsStore,
          clock: () => fakeNow,
          autoRefresh: false,
        );
        addTearDown(ctrl.dispose);
        await ctrl.refresh();

        await tester.pumpWidget(
          _wrapHome(
            settingsStore: settingsStore,
            child: V2HomeScreen(
              controller: ctrl,
              onOpenAlbum: (id, _) => openedAlbums.add(id),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final firstCardFinder = find.byKey(const Key('v2_home_card_jumpBackIn_0'));
        final secondCardFinder = find.byKey(const Key('v2_home_card_jumpBackIn_1'));
        expect(firstCardFinder, findsOneWidget);
        expect(secondCardFinder, findsOneWidget);

        final firstCardWidget = tester.widget<V2AlbumCard>(firstCardFinder);
        final secondCardWidget = tester.widget<V2AlbumCard>(secondCardFinder);
        firstCardWidget.focusNode!.requestFocus();
        await tester.pump();
        expect(firstCardWidget.focusNode!.hasFocus, isTrue);

        // ArrowRight moves focus to second card
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();
        expect(secondCardWidget.focusNode!.hasFocus, isTrue);

        // ArrowLeft moves focus back to first card
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(firstCardWidget.focusNode!.hasFocus, isTrue);

        // Enter activates the focused card
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(openedAlbums, hasLength(1));
      },
    );

    testWidgets(
      'RTL mirrors hero layout, formats Arabic-Indic digits while keeping progress LTR, and mirrors row arrow navigation',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedLibrary();
        final arStore = SettingsStore(
          initialSettings: const AppSettings(
            language: 'ar',
            arabicNumerals: true,
            userName: 'Mido',
            resumeSession: true,
          ),
        );
        addTearDown(() async {
          await arStore.flush();
          arStore.dispose();
        });
        final sessionStore = SessionStore(initialSession: makeSavedSession());
        addTearDown(sessionStore.dispose);

        final ctrl = HomePresentationController(
          repository: repo,
          playbackController: playback,
          dataCache: dataCache,
          settingsStore: arStore,
          sessionStore: sessionStore,
          clock: () => fakeNow,
          autoRefresh: false,
        );
        addTearDown(ctrl.dispose);
        await ctrl.refresh();

        await tester.pumpWidget(
          _wrapHome(
            settingsStore: arStore,
            language: 'ar',
            child: V2HomeScreen(controller: ctrl),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('مساء الخير، Mido'), findsOneWidget);
        expect(find.text('١:٤٨ / ٤:١٢'), findsOneWidget);

        // In RTL, UP NEXT sits on the left half of the hero card
        final heroRect =
            tester.getRect(find.byKey(const Key('v2_home_hero_resume')));
        final upNextRect =
            tester.getRect(find.byKey(const Key('v2_home_hero_up_next')));
        expect(upNextRect.center.dx, lessThan(heroRect.center.dx));

        // In RTL, ArrowLeft advances from card 0 to card 1
        final c0 = tester
            .widget<V2AlbumCard>(find.byKey(const Key('v2_home_card_jumpBackIn_0')));
        final c1 = tester
            .widget<V2AlbumCard>(find.byKey(const Key('v2_home_card_jumpBackIn_1')));
        c0.focusNode!.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
        await tester.pump();
        expect(c1.focusNode!.hasFocus, isTrue);
      },
    );

    testWidgets(
      'uses 0 BackdropFilters and renders cleanly across all 5 themes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await seedLibrary();
        final sessionStore = SessionStore(initialSession: makeSavedSession());
        addTearDown(sessionStore.dispose);

        final ctrl = HomePresentationController(
          repository: repo,
          playbackController: playback,
          dataCache: dataCache,
          settingsStore: settingsStore,
          sessionStore: sessionStore,
          clock: () => fakeNow,
          autoRefresh: false,
        );
        addTearDown(ctrl.dispose);
        await ctrl.refresh();

        for (final themeId in V2ThemeId.values) {
          await tester.pumpWidget(
            _wrapHome(
              settingsStore: settingsStore,
              themeId: themeId,
              child: V2HomeScreen(controller: ctrl, onNavigate: (_) {}),
            ),
          );
          await tester.pump();
          expect(find.byType(BackdropFilter), findsNothing);
          expect(tester.takeException(), isNull, reason: 'Theme $themeId failed');
        }
      },
    );

    testWidgets(
      'no overflow at 1000x600, 1280x720, 1440x900, 1920x1080 in EN and AR',
      (tester) async {
        const sizes = [
          Size(1000, 600),
          Size(1280, 720),
          Size(1440, 900),
          Size(1920, 1080),
        ];
        await seedLibrary();
        final sessionStore = SessionStore(initialSession: makeSavedSession());
        addTearDown(sessionStore.dispose);

        for (final lang in const ['en', 'ar']) {
          final store = SettingsStore(
            initialSettings: AppSettings(
              language: lang,
              arabicNumerals: lang == 'ar',
              userName: 'Mido',
              resumeSession: true,
            ),
          );
          addTearDown(() async {
            await store.flush();
            store.dispose();
          });

          final ctrl = HomePresentationController(
            repository: repo,
            playbackController: playback,
            dataCache: dataCache,
            settingsStore: store,
            sessionStore: sessionStore,
            clock: () => fakeNow,
            autoRefresh: false,
          );
          addTearDown(ctrl.dispose);
          await ctrl.refresh();

          for (final size in sizes) {
            await tester.binding.setSurfaceSize(size);
            await tester.pumpWidget(
              _wrapHome(
                settingsStore: store,
                language: lang,
                child: V2HomeScreen(controller: ctrl, onNavigate: (_) {}),
              ),
            );
            await tester.pump();
            expect(
              tester.takeException(),
              isNull,
              reason: 'Overflow at $size ($lang)',
            );
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'V2ShellGallery hosts V2HomeScreen via Home destination mode switcher across states',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: V2ShellGallery(initialHomeMode: V2GalleryHomeMode.home),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(V2HomeScreen), findsOneWidget);
        expect(find.byKey(const Key('v2_home_gallery_state_switcher')), findsOneWidget);
        expect(find.byKey(const Key('v2_home_hero_resume')), findsOneWidget);

        await tester.tap(
          find.text(AppStrings.t('home.galleryStateEmpty', language: 'en')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_empty_state')), findsOneWidget);

        await tester.tap(
          find.text(AppStrings.t('home.galleryStateStale', language: 'en')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_hero_staleSession')), findsOneWidget);

        await tester.tap(
          find.text(AppStrings.t('home.galleryStateError', language: 'en')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_home_full_error')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}

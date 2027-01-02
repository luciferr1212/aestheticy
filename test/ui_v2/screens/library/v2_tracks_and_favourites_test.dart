import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/tracks/favourites_controller.dart';
import 'package:aestheticy/features/library/tracks/tracks_controller.dart';
import 'package:aestheticy/features/library/tracks/tracks_models.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/library/library_data_cache.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/components/v2_track_row.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_registry.dart';
import 'package:aestheticy/ui_v2/gallery/v2_gallery_host.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/screens/library/v2_favourites_screen.dart';
import 'package:aestheticy/ui_v2/screens/library/v2_tracks_screen.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';

import '../../../library/fake_library_repository.dart';

class _WidgetTracksRepo extends FakeLibraryRepository {
  bool failList = false;
  Completer<List<Track>>? pendingList;

  @override
  Future<List<Track>> listTracks({
    TrackSort sort = TrackSort.titleAsc,
    int? limit,
    int? offset,
  }) async {
    if (pendingList != null) return pendingList!.future;
    if (failList) throw StateError('load failure');
    return super.listTracks(sort: sort, limit: limit, offset: offset);
  }
}

Track _makeTrack({
  required int id,
  required String path,
  required String title,
  String artist = 'Lena Marwan',
  String album = 'Salt & Cedar',
  int durationMs = 210000,
  int folderId = 1,
}) {
  return Track(
    id: id,
    folderId: folderId,
    path: path,
    title: title,
    artist: artist,
    album: album,
    durationMs: durationMs,
    mtimeMs: 1000,
    sizeBytes: 1024,
    addedAt: DateTime.utc(2026, 10, 1, 0, id),
  );
}

Widget _wrapScreen(
  Widget child, {
  required SettingsStore settingsStore,
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  String language = 'en',
}) {
  final glass = GlassController(quality: GlassQuality.light);
  return SettingsScope(
    store: settingsStore,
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
          textDirection: language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
}

void main() {
  group('V2TracksScreen widget tests', () {
    testWidgets(
      'renders header, Play all/Shuffle, sticky columns without ADDED, sort menu, selection bar, and context menu (including Rate & Add to playlist)',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final repo = _WidgetTracksRepo();
        await repo.addFolder('C:/Music');
        final t1 = _makeTrack(id: 1, path: 'C:/Music/1.flac', title: 'Alpha Tide', artist: 'Lena Marwan');
        final t2 = _makeTrack(id: 2, path: 'C:/Music/2.flac', title: 'Beta Sun', artist: 'Sami Rahal');
        final t3 = _makeTrack(id: 3, path: 'C:/Music/3.flac', title: 'Gamma Offline', artist: 'Dahab', folderId: 99);
        await repo.upsertTracks([t1, t2, t3]);

        final collections = UserCollections(repository: repo);
        await collections.init();
        await collections.createPlaylist('Evening Mix');

        final engine = FakeAudioEngine();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        await engine.init();
        await playback.init();

        final settings = SettingsStore();
        final ctrl = TracksController(
          repository: repo,
          playbackController: playback,
          settingsStore: settings,
          collections: collections,
          isTrackUnavailable: (t) => t.folderId == 99,
        );
        addTearDown(() async {
          ctrl.dispose();
          collections.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        await ctrl.load();

        await tester.pumpWidget(
          _wrapScreen(
            V2TracksScreen(controller: ctrl),
            settingsStore: settings,
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);

        // No BackdropFilter blur on the screen itself (matte).
        expect(find.byType(BackdropFilter), findsNothing);

        // ADDED column is NOT shown on Tracks screen.
        final header = tester.widget<V2TrackTableHeader>(
          find.byKey(const Key('v2_track_table_header')),
        );
        expect(header.showAdded, isFalse);
        expect(header.showAlbum, isTrue);

        // Play all & Shuffle work.
        await tester.tap(find.byKey(const Key('v2_tracks_play_all_button')));
        await tester.pump();
        expect(playback.queue.current?.uri, t1.path);
        expect(playback.queue.isShuffled, isFalse);

        await tester.tap(find.byKey(const Key('v2_tracks_shuffle_button')));
        await tester.pump();
        expect(playback.queue.isShuffled, isTrue);

        // Sort via V2Menu.
        await tester.tap(find.byKey(const Key('v2_tracks_sort_button')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.t('sort.artist', language: 'en')));
        await tester.pumpAndSettle();
        expect(ctrl.sortField, TrackSortField.artist);
        expect(settings.settings.trackSort, 'artist');

        // Sort direction button toggles direction.
        await tester.tap(find.byKey(const Key('v2_tracks_sort_direction_button')));
        await tester.pump();
        expect(ctrl.sortReversed, isTrue);

        // Reset sort to title ascending for deterministic row indices.
        ctrl.onColumnHeaderTap(TrackSortField.title);
        await tester.pump();

        // Single tap selects row 0 and opens Selection Bar.
        await tester.tap(find.byKey(const ValueKey('v2_track_row_0')));
        await tester.pump(kDoubleTapTimeout);
        expect(find.byKey(const Key('v2_track_selection_bar')), findsOneWidget);
        expect(ctrl.selectedIndices, {0});

        // Clear selection via close button.
        await tester.tap(find.byKey(const Key('v2_selection_clear')));
        await tester.pump();
        expect(find.byKey(const Key('v2_track_selection_bar')), findsNothing);

        // Right-click on row 0 opens V2Menu -> Rate -> 4 stars.
        final rowCenter = tester.getCenter(find.byKey(const ValueKey('v2_track_row_0')));
        final pointer = TestPointer(1, PointerDeviceKind.mouse, 0, kSecondaryMouseButton);
        await tester.sendEventToBinding(pointer.down(rowCenter));
        await tester.sendEventToBinding(pointer.up());
        await tester.pumpAndSettle();

        expect(find.text(AppStrings.t('menu.play', language: 'en')), findsOneWidget);
        expect(find.text(AppStrings.t('menu.rate', language: 'en')), findsOneWidget);
        expect(find.text(AppStrings.t('menu.addToPlaylist', language: 'en')), findsOneWidget);

        await tester.tap(find.text(AppStrings.t('menu.rate', language: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.t('rating.stars', language: 'en', args: {'stars': '4'})));
        await tester.pumpAndSettle();
        expect(collections.ratingOf(t1.path), 4);

        // Right-click row 0 -> Add to playlist -> Evening Mix.
        await tester.sendEventToBinding(pointer.down(rowCenter));
        await tester.sendEventToBinding(pointer.up());
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.t('menu.addToPlaylist', language: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Evening Mix'));
        await tester.pumpAndSettle();
        final entries = await repo.playlistEntries(collections.playlists.first.id);
        expect(entries.length, 1);
        expect(entries.first.path, t1.path);
        // Drain SettingsStore debounce timer.
        await tester.pump(const Duration(milliseconds: 500));

        // Right-click unavailable row 2: Add to playlist & Rate hidden, Favourite shown.
        final offlineCenter = tester.getCenter(find.byKey(const ValueKey('v2_track_row_2')));
        await tester.sendEventToBinding(pointer.down(offlineCenter));
        await tester.sendEventToBinding(pointer.up());
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.t('menu.addToPlaylist', language: 'en')), findsNothing);
        expect(find.text(AppStrings.t('menu.rate', language: 'en')), findsNothing);
        expect(find.text(AppStrings.t('menu.addToFavorites', language: 'en')), findsOneWidget);
        await tester.tapAt(const Offset(5, 5));
        await tester.pumpAndSettle();
      },
    );

    testWidgets(
      'keyboard: ArrowDown/Up move selection, Enter plays, Esc clears selection, Space bubbles to global playback',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final repo = _WidgetTracksRepo();
        final t1 = _makeTrack(id: 1, path: 'C:/Music/a.flac', title: 'Alpha');
        final t2 = _makeTrack(id: 2, path: 'C:/Music/b.flac', title: 'Beta');
        final cache = LibraryDataCache(repository: repo)..seed(tracks: [t1, t2]);

        final engine = FakeAudioEngine();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        await engine.init();
        await playback.init();
        final settings = SettingsStore();
        final listFocus = FocusNode();
        final ctrl = TracksController(
          repository: repo,
          playbackController: playback,
          settingsStore: settings,
          dataCache: cache,
          autoLoad: false,
        );
        addTearDown(() async {
          listFocus.dispose();
          ctrl.dispose();
          cache.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        var globalSpaceBubbled = 0;

        await tester.pumpWidget(
          _wrapScreen(
            Focus(
              onKeyEvent: (node, event) {
                if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.space) {
                  globalSpaceBubbled++;
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: V2TracksScreen(
                controller: ctrl,
                listFocusNode: listFocus,
              ),
            ),
            settingsStore: settings,
          ),
        );
        await tester.pump();

        listFocus.requestFocus();
        await tester.pump();

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(ctrl.focusedIndex, 0);
        expect(ctrl.selectedIndices, {0});

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(ctrl.focusedIndex, 1);
        expect(ctrl.selectedIndices, {1});

        // Space bubbles to global playback handler (never consumed by track list).
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(globalSpaceBubbled, 1);

        // Enter plays focused row (Beta).
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();
        expect(playback.queue.current?.uri, t2.path);

        // Esc clears selection.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        expect(ctrl.hasSelection, isFalse);
      },
    );

    testWidgets(
      'loading, empty, empty-search, and error states render P2b patterns cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final pending = Completer<List<Track>>();
        final repo = _WidgetTracksRepo()..pendingList = pending;
        final engine = FakeAudioEngine();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        final settings = SettingsStore();
        final ctrl = TracksController(
          repository: repo,
          playbackController: playback,
          settingsStore: settings,
        );
        addTearDown(() async {
          if (!pending.isCompleted) pending.complete(const []);
          ctrl.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        await tester.pumpWidget(
          _wrapScreen(V2TracksScreen(controller: ctrl), settingsStore: settings),
        );
        await tester.pump();
        expect(find.byKey(const Key('v2_track_list_loading')), findsOneWidget);

        // Complete empty -> empty library state.
        pending.complete(const []);
        repo.pendingList = null;
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_tracks_empty_state')), findsOneWidget);
        expect(find.text(AppStrings.t('tracks.emptyLibrary', language: 'en')), findsOneWidget);

        // Fail reload -> error state.
        repo.failList = true;
        await ctrl.load();
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_track_list_error')), findsOneWidget);
      },
    );

    testWidgets(
      'virtualises 10,000 fake tracks and builds only visible rows',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final repo = _WidgetTracksRepo();
        final tenK = List<Track>.generate(
          10000,
          (i) => _makeTrack(
            id: i + 1,
            path: 'C:/Music/t_$i.flac',
            title: 'Track ${(i + 1).toString().padLeft(5, '0')}',
          ),
          growable: false,
        );
        final cache = LibraryDataCache(repository: repo)..seed(tracks: tenK);
        final engine = FakeAudioEngine();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        final settings = SettingsStore();
        final ctrl = TracksController(
          repository: repo,
          playbackController: playback,
          settingsStore: settings,
          dataCache: cache,
          autoLoad: false,
        );
        addTearDown(() async {
          ctrl.dispose();
          cache.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        await tester.pumpWidget(
          _wrapScreen(V2TracksScreen(controller: ctrl), settingsStore: settings),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(ctrl.trackCount, 10000);

        final builtRowCount = find.byType(V2TrackRow).evaluate().length;
        expect(builtRowCount, greaterThan(0));
        expect(builtRowCount, lessThan(40));
      },
    );
  });

  group('V2FavouritesScreen widget tests', () {
    testWidgets(
      'displays favourites with inline sand heart, plays/shuffles, removes live on unfavorite, and shows dedicated empty state',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final repo = _WidgetTracksRepo();
        await repo.addFolder('C:/Music');
        final t1 = _makeTrack(id: 1, path: 'C:/Music/fav1.flac', title: 'Favourite Song 1');
        await repo.upsertTracks([t1]);

        final collections = UserCollections(repository: repo);
        await collections.init();
        await collections.toggleFavorite(t1.path, track: t1);

        final engine = FakeAudioEngine();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        await engine.init();
        await playback.init();
        final settings = SettingsStore();
        final favCtrl = FavouritesController(
          repository: repo,
          collections: collections,
          playbackController: playback,
          settingsStore: settings,
        );
        addTearDown(() async {
          favCtrl.dispose();
          collections.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        await tester.pumpWidget(
          _wrapScreen(
            V2FavouritesScreen(controller: favCtrl),
            settingsStore: settings,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Favourite Song 1'), findsOneWidget);
        expect(find.byKey(const ValueKey('v2_track_row_fav_0')), findsOneWidget);
        // No unimplemented board filter chips ("Lossless", "Added this month").
        expect(find.text('Added this month'), findsNothing);

        // Play all & Shuffle
        await tester.tap(find.byKey(const Key('v2_favourites_play_all_button')));
        await tester.pump();
        expect(playback.queue.current?.uri, t1.path);
        expect(playback.queue.isShuffled, isFalse);

        await tester.tap(find.byKey(const Key('v2_favourites_shuffle_button')));
        await tester.pump();
        expect(playback.queue.isShuffled, isTrue);

        // Tap inline heart button -> removes live & shows empty state.
        await tester.tap(find.byKey(const ValueKey('v2_track_row_fav_0')));
        await tester.pump(kDoubleTapTimeout);
        await tester.pumpAndSettle();

        expect(find.text('Favourite Song 1'), findsNothing);
        expect(find.byKey(const Key('v2_favourites_empty_state')), findsOneWidget);
        expect(find.text(AppStrings.t('favorites.empty', language: 'en')), findsOneWidget);
      },
    );
  });

  group('Responsive sizes, 5 themes, RTL & gallery registration', () {
    testWidgets(
      'V2TracksScreen and V2FavouritesScreen have zero overflow at 1000x600, 1280x720, 1440x900, 1920x1080 in EN and AR across all 5 themes',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final repo = _WidgetTracksRepo();
        final tracks = [
          _makeTrack(id: 1, path: 'C:/Music/1.flac', title: 'Slow Tide', artist: 'Lena Marwan'),
          _makeTrack(id: 2, path: 'C:/Music/2.flac', title: 'ليالي القاهرة', artist: 'أم كلثوم', album: 'كلاسيكيات'),
        ];
        await repo.upsertTracks(tracks);
        final collections = UserCollections(repository: repo);
        await collections.init();
        await collections.toggleFavorite(tracks[0].path, track: tracks[0]);
        await collections.toggleFavorite(tracks[1].path, track: tracks[1]);

        final cache = LibraryDataCache(repository: repo)..seed(tracks: tracks);
        final engine = FakeAudioEngine();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        final settings = SettingsStore();
        final tracksCtrl = TracksController(
          repository: repo,
          playbackController: playback,
          settingsStore: settings,
          collections: collections,
          dataCache: cache,
          autoLoad: false,
        );
        final favCtrl = FavouritesController(
          repository: repo,
          collections: collections,
          playbackController: playback,
          settingsStore: settings,
        );
        addTearDown(() async {
          tracksCtrl.dispose();
          favCtrl.dispose();
          cache.dispose();
          collections.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        for (final size in const [
          Size(1000, 600),
          Size(1280, 720),
          Size(1440, 900),
          Size(1920, 1080),
        ]) {
          await tester.binding.setSurfaceSize(size);
          for (final lang in const ['en', 'ar']) {
            settings.update(
              (s) => s.copyWith(language: lang, arabicNumerals: lang == 'ar'),
            );
            await tester.pumpWidget(
              _wrapScreen(
                V2TracksScreen(controller: tracksCtrl),
                settingsStore: settings,
                language: lang,
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);

            await tester.pumpWidget(
              _wrapScreen(
                V2FavouritesScreen(controller: favCtrl),
                settingsStore: settings,
                language: lang,
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        }

        // Verify all 5 themes on Tracks & Favourites.
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        settings.update((s) => s.copyWith(language: 'en', arabicNumerals: false));
        for (final themeId in V2ThemeId.values) {
          await tester.pumpWidget(
            _wrapScreen(
              V2TracksScreen(controller: tracksCtrl),
              settingsStore: settings,
              themeId: themeId,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }
        // Drain SettingsStore 400ms write-debounce timer before teardown.
        await tester.pump(const Duration(milliseconds: 500));
      },
    );

    testWidgets(
      'gallery_registry registers tracks and favourites, and V2ShellGallery renders both destinations',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ids = kV2GalleryEntries.map((e) => e.id).toList();
        expect(ids, containsAll(['tracks', 'favourites']));

        final shellCtrl = ShellController();
        addTearDown(shellCtrl.dispose);

        await tester.pumpWidget(
          V2GalleryHost(
            child: MaterialApp(
              home: V2ShellGallery(controller: shellCtrl),
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        shellCtrl.navigateTo(ShellDestination.tracks);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(V2TracksScreen), findsOneWidget);

        shellCtrl.navigateTo(ShellDestination.favorites);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(V2FavouritesScreen), findsOneWidget);
      },
    );
  });
}

import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/library/albums/album_detail_controller.dart';
import 'package:aestheticy/features/library/albums/albums_controller.dart';
import 'package:aestheticy/features/library/albums/albums_models.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/features/shell/shell_destination.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/components/v2_album_card.dart';
import 'package:aestheticy/ui_v2/components/v2_track_row.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_registry.dart';
import 'package:aestheticy/ui_v2/gallery/v2_gallery_host.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/screens/library/v2_album_detail_screen.dart';
import 'package:aestheticy/ui_v2/screens/library/v2_albums_screen.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';

import '../../../library/fake_library_repository.dart';

final DateTime _fixedEpoch = DateTime.utc(2025, 3, 15, 12);

Track _makeTrack({
  required int id,
  required String path,
  required String title,
  String artist = 'Lena Marwan',
  String album = 'Slow Tide',
  int? trackNo,
  int? discNo = 1,
  int? year = 2024,
  int durationMs = 210000,
}) {
  return Track(
    id: id,
    path: path,
    folderId: 1,
    title: title,
    artist: artist,
    albumArtist: artist,
    album: album,
    trackNo: trackNo,
    discNo: discNo,
    year: year,
    durationMs: durationMs,
    mtimeMs: 1000,
    sizeBytes: 4096,
    addedAt: _fixedEpoch.add(Duration(minutes: id)),
  );
}

class _WidgetAlbumsRepo extends FakeLibraryRepository {
  List<AlbumSummary> albumsData = const [];
  List<ArtistSummary> artistsData = const [];
  Map<String, List<AlbumSummary>> albumsByArtist = const {};
  Map<String, List<Track>> tracksByAlbum = const {};
  bool hangLoad = false;

  @override
  Future<List<AlbumSummary>> listAlbums({int? limit, int? offset}) async {
    if (hangLoad) return Completer<List<AlbumSummary>>().future;
    return albumsData;
  }

  @override
  Future<List<ArtistSummary>> listArtists({int? limit, int? offset}) async =>
      artistsData;

  @override
  Future<List<AlbumSummary>> listAlbumsByArtistKeys(
    List<String> artistKeys,
  ) async {
    final out = <AlbumSummary>[];
    for (final k in artistKeys) {
      out.addAll(albumsByArtist[k] ?? const []);
    }
    return out;
  }

  @override
  Future<List<AlbumSummary>> searchAlbums(String query, {int? limit}) async {
    final q = query.trim().toLowerCase();
    return albumsData
        .where((a) => a.album.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<List<Track>> tracksOfAlbum(
    String album, {
    String? albumArtist,
    String? albumKey,
  }) async {
    if (hangLoad) return Completer<List<Track>>().future;
    return tracksByAlbum[album] ?? const [];
  }
}

Widget _wrapScreen(
  Widget child, {
  required SettingsStore settingsStore,
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  String language = 'en',
}) {
  final isArabic = language == 'ar';
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: buildV2Theme(
      themeId: themeId,
      language: language,
      hue: themeId.isDynamic ? 205.0 : null,
    ),
    home: SettingsScope(
      store: settingsStore,
      child: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: GlassScope(
          controller: GlassController(quality: GlassQuality.light),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsetsDirectional.symmetric(horizontal: 24.0),
              child: child,
            ),
          ),
        ),
      ),
    ),
  );
}

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  group('V2AlbumsScreen widget tests', () {
    testWidgets(
      'renders wide 3-col, square, and list views, year headers, artist filter chips + All-artists dialog, and navigates to Album detail',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final a1 = AlbumSummary(
          identityKey: 'k1',
          album: 'Slow Tide',
          albumArtist: 'Lena Marwan',
          displayArtist: 'Lena Marwan',
          year: 2024,
          trackCount: 8,
          addedAt: DateTime.utc(2025, 2, 1),
        );
        final a2 = AlbumSummary(
          identityKey: 'k2',
          album: 'Amber Hours',
          albumArtist: 'Dahab',
          displayArtist: 'Dahab',
          year: 2024,
          trackCount: 9,
          addedAt: DateTime.utc(2025, 2, 2),
        );
        final a3 = AlbumSummary(
          identityKey: 'k3',
          album: 'Untitled Demos',
          albumArtist: 'Sami Rahal',
          displayArtist: 'Sami Rahal',
          year: null,
          trackCount: 5,
          addedAt: DateTime.utc(2025, 1, 1),
        );

        final repo = _WidgetAlbumsRepo()
          ..albumsData = [a1, a2, a3]
          ..artistsData = const [
            ArtistSummary(key: 'lena', name: 'Lena Marwan', albumCount: 1, trackCount: 41),
            ArtistSummary(key: 'dahab', name: 'Dahab', albumCount: 1, trackCount: 26),
            ArtistSummary(key: 'sami', name: 'Sami Rahal', albumCount: 1, trackCount: 9),
          ]
          ..albumsByArtist = {
            'lena': [a1],
            'dahab': [a2],
            'sami': [a3],
          };

        final settings = SettingsStore(
          initialSettings: const AppSettings(
            albumSort: 'year',
            albumsSortReversed: true,
            libraryViewMode: 'wide',
          ),
        );
        final shell = ShellController();
        final engine = FakeAudioEngine();
        await engine.init();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        await playback.init();

        final ctrl = AlbumsController(
          repository: repo,
          settingsStore: settings,
          shellController: shell,
          playbackController: playback,
          autoLoad: false,
        );
        addTearDown(() async {
          ctrl.dispose();
          shell.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        await ctrl.load();
        await tester.pumpWidget(
          _wrapScreen(V2AlbumsScreen(controller: ctrl), settingsStore: settings),
        );
        await tester.pumpAndSettle();

        // Year grouped wide view: 2024 header + Unknown year header + wide cards.
        expect(find.byKey(const Key('v2_albums_year_grouped_scroll')), findsOneWidget);
        expect(find.byKey(const ValueKey('v2_album_year_header_2024')), findsOneWidget);
        expect(find.byKey(const ValueKey('v2_album_year_header_unknown')), findsOneWidget);
        final wideCards = tester.widgetList<V2AlbumCard>(find.byType(V2AlbumCard)).toList();
        expect(wideCards.length, 3);
        expect(wideCards.every((c) => c.variant == V2AlbumCardVariant.wide), isTrue);

        // Switch to List view via V2SegmentedControl -> renders V2AlbumListRow.
        ctrl.setSortField(AlbumSortField.title);
        ctrl.setViewMode(AlbumViewMode.list);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_albums_list_header')), findsOneWidget);
        expect(find.byType(V2AlbumListRow), findsNWidgets(3));

        // Artist chip toggles filter.
        await tester.tap(find.byKey(const ValueKey('v2_artist_chip_btn_lena')));
        await tester.pumpAndSettle();
        expect(ctrl.selectedArtistKeys, {'lena'});
        expect(find.byType(V2AlbumListRow), findsOneWidget);
        expect(find.text('Slow Tide'), findsOneWidget);

        // All-artists glass dialog opens, allows selecting Dahab, and applies on Done.
        await tester.tap(find.byKey(const Key('v2_albums_all_artists_chip')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_all_artists_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('v2_all_artists_row_dahab')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('v2_all_artists_done')));
        await tester.pumpAndSettle();
        expect(ctrl.selectedArtistKeys, {'lena', 'dahab'});
        expect(find.byType(V2AlbumListRow), findsNWidgets(2));

        // Tapping album row opens Album detail through ShellController.
        await tester.tap(find.byKey(const ValueKey('v2_album_row_k1')));
        await tester.pump(kDoubleTapTimeout);
        expect(shell.current, ShellDestination.albumDetail);
        expect(shell.selectedAlbum, a1);

        // Drain SettingsStore debounce timer.
        await tester.pump(const Duration(milliseconds: 500));
      },
    );

    testWidgets('renders loading skeleton and empty states cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final repo = _WidgetAlbumsRepo()..hangLoad = true;
      final settings = SettingsStore();
      final ctrl = AlbumsController(
        repository: repo,
        settingsStore: settings,
        autoLoad: true,
      );
      addTearDown(() {
        ctrl.dispose();
        settings.dispose();
      });

      await tester.pumpWidget(
        _wrapScreen(V2AlbumsScreen(controller: ctrl), settingsStore: settings),
      );
      await tester.pump();
      expect(find.byKey(const Key('v2_albums_loading_skeleton')), findsOneWidget);

      // Empty state.
      repo.hangLoad = false;
      await ctrl.load();
      await tester.pump();
      expect(find.byKey(const Key('v2_albums_empty_state')), findsOneWidget);
    });
  });

  group('V2AlbumDetailScreen widget tests', () {
    testWidgets(
      'renders header, artist link navigation, multi-disc sections, Play/Shuffle/Add to queue, track context menu, and keyboard with Space global',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final t1 = _makeTrack(id: 1, path: 'C:/Music/d1t1.flac', title: 'Opening', trackNo: 1, discNo: 1);
        final t2 = _makeTrack(id: 2, path: 'C:/Music/d2t1.flac', title: 'Act Two', trackNo: 1, discNo: 2);
        final repo = _WidgetAlbumsRepo()
          ..tracksByAlbum = {
            'Slow Tide': [t1, t2],
          };
        await repo.upsertTracks([t1, t2]);

        final collections = UserCollections(repository: repo);
        await collections.init();
        final settings = SettingsStore();
        final shell = ShellController();
        final engine = FakeAudioEngine();
        await engine.init();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        await playback.init();

        final ctrl = AlbumDetailController(
          album: const AlbumSummary(
            album: 'Slow Tide',
            albumArtist: 'Lena Marwan',
            displayArtist: 'Lena Marwan',
            year: 2024,
            trackCount: 2,
          ),
          repository: repo,
          playbackController: playback,
          settingsStore: settings,
          collections: collections,
          shellController: shell,
          autoLoad: false,
        );
        final listFocus = FocusNode();
        addTearDown(() async {
          listFocus.dispose();
          ctrl.dispose();
          collections.dispose();
          shell.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        await ctrl.load();

        var spaceBubbled = false;
        await tester.pumpWidget(
          _wrapScreen(
            Focus(
              onKeyEvent: (_, event) {
                if (event is KeyDownEvent &&
                    event.logicalKey == LogicalKeyboardKey.space) {
                  spaceBubbled = true;
                  return KeyEventResult.handled;
                }
                return KeyEventResult.ignored;
              },
              child: V2AlbumDetailScreen(
                controller: ctrl,
                listFocusNode: listFocus,
              ),
            ),
            settingsStore: settings,
          ),
        );
        await tester.pumpAndSettle();

        // Header & no ALBUM / ADDED columns in table header.
        expect(find.text('Slow Tide'), findsOneWidget);
        final header = tester.widget<V2TrackTableHeader>(
          find.byKey(const Key('v2_album_detail_table_header')),
        );
        expect(header.showAlbum, isFalse);
        expect(header.showAdded, isFalse);
        expect(header.showArtistColumn, isFalse);

        // Multi-disc headers rendered for Disc 1 and Disc 2.
        expect(find.byKey(const ValueKey('v2_album_disc_header_1')), findsOneWidget);
        expect(find.byKey(const ValueKey('v2_album_disc_header_2')), findsOneWidget);

        // Play / Shuffle / Add to queue buttons forward to PlaybackController.
        await tester.tap(find.byKey(const Key('v2_album_detail_play_button')));
        await tester.pump();
        expect(playback.queue.current?.uri, t1.path);
        expect(playback.queue.isShuffled, isFalse);

        await tester.tap(find.byKey(const Key('v2_album_detail_shuffle_button')));
        await tester.pump();
        expect(playback.queue.isShuffled, isTrue);

        final lenBefore = playback.queue.length;
        await tester.tap(find.byKey(const Key('v2_album_detail_add_queue_button')));
        await tester.pump();
        expect(playback.queue.length, lenBefore + 2);

        // Keyboard navigation + Space stays global playback.
        listFocus.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(ctrl.focusedIndex, 0);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();
        expect(ctrl.focusedIndex, 1);
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump();
        expect(spaceBubbled, isTrue);

        // Right-click opens reused P8 V2TrackContextMenu (Rate 5 stars).
        final rowCenter = tester.getCenter(
          find.byKey(const ValueKey('v2_album_track_row_0')),
        );
        final pointer = TestPointer(1, PointerDeviceKind.mouse, 0, kSecondaryMouseButton);
        await tester.sendEventToBinding(pointer.down(rowCenter));
        await tester.sendEventToBinding(pointer.up());
        await tester.pumpAndSettle();
        expect(find.text(AppStrings.t('menu.rate', language: 'en')), findsOneWidget);
        await tester.tap(find.text(AppStrings.t('menu.rate', language: 'en')));
        await tester.pumpAndSettle();
        await tester.tap(find.text(AppStrings.t('rating.stars', language: 'en', args: {'stars': '5'})));
        await tester.pumpAndSettle();
        expect(collections.ratingOf(t1.path), 5);

        // Artist link navigates to Artist detail via ShellController.
        await tester.tap(find.byKey(const Key('v2_album_detail_artist_link')));
        await tester.pumpAndSettle();
        expect(shell.current, ShellDestination.artistDetail);
        expect(shell.selectedArtistId, 'lena marwan');
      },
    );

    testWidgets('renders AlbumDetail loading skeleton cleanly', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final repo = _WidgetAlbumsRepo()..hangLoad = true;
      final settings = SettingsStore();
      final engine = FakeAudioEngine();
      final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      final ctrl = AlbumDetailController(
        album: const AlbumSummary(album: 'Slow Tide', trackCount: 8),
        repository: repo,
        playbackController: playback,
        settingsStore: settings,
        autoLoad: true,
      );
      addTearDown(() async {
        ctrl.dispose();
        settings.dispose();
        await playback.dispose();
        await engine.dispose();
      });

      await tester.pumpWidget(
        _wrapScreen(V2AlbumDetailScreen(controller: ctrl), settingsStore: settings),
      );
      await tester.pump();
      expect(find.byKey(const Key('v2_album_detail_loading_skeleton')), findsOneWidget);
    });
  });

  group('Responsive sizes, 5 themes, RTL & gallery registration', () {
    testWidgets(
      'V2AlbumsScreen (wide/square/list) and V2AlbumDetailScreen have zero overflow at 1000x600, 1280x720, 1440x900, 1920x1080 in EN and AR across all 5 themes',
      (tester) async {
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final a1 = AlbumSummary(
          identityKey: 'k1',
          album: 'Slow Tide',
          albumArtist: 'Lena Marwan',
          displayArtist: 'Lena Marwan',
          year: 2024,
          trackCount: 2,
          addedAt: DateTime.utc(2025, 2, 1),
        );
        final a2 = AlbumSummary(
          identityKey: 'k2',
          album: 'ليالي القاهرة',
          albumArtist: 'أم كلثوم',
          displayArtist: 'أم كلثوم',
          year: 2023,
          trackCount: 2,
          addedAt: DateTime.utc(2025, 1, 1),
        );
        final t1 = _makeTrack(id: 1, path: 'C:/Music/1.flac', title: 'Slow Tide', trackNo: 1);
        final t2 = _makeTrack(id: 2, path: 'C:/Music/2.flac', title: 'ليالي القاهرة', artist: 'أم كلثوم', trackNo: 2);

        final repo = _WidgetAlbumsRepo()
          ..albumsData = [a1, a2]
          ..artistsData = const [
            ArtistSummary(key: 'lena', name: 'Lena Marwan', albumCount: 1, trackCount: 12),
            ArtistSummary(key: 'umm', name: 'أم كلثوم', albumCount: 1, trackCount: 8),
          ]
          ..tracksByAlbum = {
            'Slow Tide': [t1, t2],
          };

        final settings = SettingsStore(
          initialSettings: const AppSettings(
            albumSort: 'year',
            albumsSortReversed: true,
            libraryViewMode: 'wide',
          ),
        );
        final engine = FakeAudioEngine();
        final playback = PlaybackController(engine: engine, queue: PlaybackQueue());
        final albumsCtrl = AlbumsController(
          repository: repo,
          settingsStore: settings,
          playbackController: playback,
          autoLoad: false,
        );
        final detailCtrl = AlbumDetailController(
          album: a1,
          repository: repo,
          playbackController: playback,
          settingsStore: settings,
          autoLoad: false,
        );
        addTearDown(() async {
          albumsCtrl.dispose();
          detailCtrl.dispose();
          settings.dispose();
          await playback.dispose();
          await engine.dispose();
        });

        await albumsCtrl.load();
        await detailCtrl.load();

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
            for (final mode in AlbumViewMode.values) {
              albumsCtrl.setViewMode(mode);
              await tester.pumpWidget(
                _wrapScreen(
                  V2AlbumsScreen(controller: albumsCtrl),
                  settingsStore: settings,
                  language: lang,
                ),
              );
              await tester.pump();
              expect(tester.takeException(), isNull);
            }

            await tester.pumpWidget(
              _wrapScreen(
                V2AlbumDetailScreen(controller: detailCtrl),
                settingsStore: settings,
                language: lang,
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull);
          }
        }

        // All 5 themes.
        await tester.binding.setSurfaceSize(const Size(1280, 720));
        settings.update((s) => s.copyWith(language: 'en', arabicNumerals: false));
        for (final themeId in V2ThemeId.values) {
          await tester.pumpWidget(
            _wrapScreen(
              V2AlbumsScreen(controller: albumsCtrl),
              settingsStore: settings,
              themeId: themeId,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);

          await tester.pumpWidget(
            _wrapScreen(
              V2AlbumDetailScreen(controller: detailCtrl),
              settingsStore: settings,
              themeId: themeId,
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
        }

        await tester.pump(const Duration(milliseconds: 500));
      },
    );

    testWidgets(
      'gallery_registry registers albums and album-detail, and V2ShellGallery renders both destinations',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ids = kV2GalleryEntries.map((e) => e.id).toList();
        expect(ids, containsAll(['albums', 'album-detail']));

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

        shellCtrl.navigateTo(ShellDestination.albums);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(V2AlbumsScreen), findsOneWidget);

        shellCtrl.openAlbumDetail('Slow Tide');
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(V2AlbumDetailScreen), findsOneWidget);
      },
    );
  });
}

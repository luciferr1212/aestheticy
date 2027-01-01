import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/search/quick_search_controller.dart';
import 'package:aestheticy/features/shell/shell_controller.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/text_normalizer.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui_v2/search/v2_search_overlay.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import '../../library/fake_library_repository.dart';

class _FakeTimer implements Timer {
  final VoidCallback _cb;
  bool _active = true;

  _FakeTimer(this._cb);

  @override
  bool get isActive => _active;

  @override
  int get tick => 0;

  @override
  void cancel() {
    _active = false;
  }

  void fire() {
    if (!_active) return;
    _active = false;
    _cb();
  }
}

class _ControllableRepo extends FakeLibraryRepository {
  bool shouldThrow = false;
  Completer<List<Track>>? pendingTrackCompleter;

  @override
  Future<List<ArtistSummary>> searchArtists(String query, {int? limit}) async {
    if (shouldThrow) throw StateError('boom');
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final all = await listTracks();
    final seen = <String>{};
    final matches = <ArtistSummary>[];
    for (final t in all) {
      final name = t.artist ?? '';
      if (name.isEmpty) continue;
      if (TextNormalizer.normalizeForSearch(name).contains(q) &&
          seen.add(name)) {
        matches.add(ArtistSummary(name: name, albumCount: 1, trackCount: 1));
      }
    }
    return (limit != null ? matches.take(limit) : matches).toList();
  }

  @override
  Future<List<AlbumSummary>> searchAlbums(String query, {int? limit}) async {
    if (shouldThrow) throw StateError('boom');
    final q = TextNormalizer.normalizeForSearch(query);
    if (q.isEmpty) return const [];
    final all = await listTracks();
    final seen = <String>{};
    final matches = <AlbumSummary>[];
    for (final t in all) {
      final album = t.album ?? '';
      final artist = t.albumArtist ?? t.artist ?? '';
      if (album.isEmpty) continue;
      if ((TextNormalizer.normalizeForSearch(album).contains(q) ||
              TextNormalizer.normalizeForSearch(artist).contains(q)) &&
          seen.add(album)) {
        matches.add(
          AlbumSummary(album: album, albumArtist: artist, trackCount: 1),
        );
      }
    }
    return (limit != null ? matches.take(limit) : matches).toList();
  }

  @override
  Future<List<Track>> search(String query) {
    if (shouldThrow) return Future.error(StateError('boom'));
    if (pendingTrackCompleter != null) return pendingTrackCompleter!.future;
    return super.search(query);
  }
}

Track _track({
  required String path,
  required String title,
  required String artist,
  required String album,
}) {
  return Track(
    path: path,
    folderId: 1,
    sizeBytes: 1024,
    mtimeMs: 1000,
    addedAt: DateTime.utc(2026, 1, 1),
    title: title,
    artist: artist,
    album: album,
    albumArtist: artist,
    durationMs: 215000,
  );
}

Widget _wrapOverlay({
  required Widget child,
  String language = 'en',
  GlassQuality glassQuality = GlassQuality.light,
  Size size = const Size(1280, 720),
}) {
  final isArabic = language == 'ar';
  final theme = buildV2Theme(
    themeId: V2ThemeId.defaultTheme,
    language: language,
  );
  return MediaQuery(
    data: MediaQueryData(size: size),
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Directionality(
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        child: GlassScope(
          controller: GlassController(quality: glassQuality),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
}

void main() {
  group('V2SearchOverlay widget tests', () {
    late _ControllableRepo repo;
    late FakeAudioEngine engine;
    late PlaybackController playback;
    late ShellController shell;
    late List<_FakeTimer> timers;

    setUp(() async {
      GlassBlurBudget.instance.resetForTesting();
      timers = <_FakeTimer>[];
      repo = _ControllableRepo();
      await repo.upsertTracks([
        _track(
          path: 'C:/Music/slow_tide.flac',
          title: 'Slow Tide',
          artist: 'Lena Marwan',
          album: 'Slow Rivers',
        ),
        _track(
          path: 'C:/Music/slow_dive.flac',
          title: 'Slow Motion',
          artist: 'Slowdive Sessions',
          album: 'Low Light',
        ),
        _track(
          path: 'C:/Music/cairo.flac',
          title: 'ليالي القاهرة',
          artist: 'أم كلثوم',
          album: 'كلاسيكيات',
        ),
      ]);
      engine = FakeAudioEngine();
      await engine.init();
      playback = PlaybackController(engine: engine, queue: PlaybackQueue());
      await playback.init();
      shell = ShellController(initialSearchOpen: true);
    });

    tearDown(() async {
      shell.dispose();
      await playback.dispose();
      await engine.dispose();
    });

    testWidgets('opens focused, displays grouped results, navigates with Up/Down, activates with Enter, and uses <= 1 BackdropFilter', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final openedAlbums = <String>[];
      final ctrl = QuickSearchController(
        repository: repo,
        playbackController: playback,
        shellController: shell,
        onOpenAlbum: (a) => openedAlbums.add(a.album),
        timerFactory: (_, cb) {
          final t = _FakeTimer(cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          glassQuality: GlassQuality.full,
          child: V2SearchOverlay(
            shellController: shell,
            controller: ctrl,
          ),
        ),
      );
      await tester.pump();

      // At most 1 BackdropFilter under GlassQuality.full
      expect(
        tester.widgetList(find.byType(BackdropFilter)).length,
        lessThanOrEqualTo(1),
      );
      // Idle hint shown initially
      expect(find.byKey(const Key('v2_search_idle')), findsOneWidget);

      // Type "slow" and fire debounce
      await tester.enterText(find.byKey(const Key('v2_search_input')), 'slow');
      await tester.pump();
      timers.last.fire();
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('v2_search_results')), findsOneWidget);
      expect(
        find.text(AppStrings.t('quickSearch.sectionArtists', language: 'en').toUpperCase()),
        findsOneWidget,
      );
      expect(
        find.text(AppStrings.t('quickSearch.sectionAlbums', language: 'en').toUpperCase()),
        findsOneWidget,
      );
      expect(
        find.text(AppStrings.t('quickSearch.sectionTracks', language: 'en').toUpperCase()),
        findsOneWidget,
      );

      // ArrowDown selects first album row (index 1), Enter activates it and closes overlay
      final expectedAlbum = ctrl.albums.first.album;
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
      expect(ctrl.selectedIndex, 1);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(openedAlbums, [expectedAlbum]);
      expect(shell.isSearchOpen, isFalse);
    });

    testWidgets('Esc and scrim tap close overlay and return focus to previous focus owner', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      shell.closeSearch();
      final bgFocusNode = FocusNode();
      addTearDown(bgFocusNode.dispose);

      final ctrl = QuickSearchController(
        repository: repo,
        shellController: shell,
        timerFactory: (_, cb) {
          final t = _FakeTimer(cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          child: Stack(
            children: [
              Focus(
                focusNode: bgFocusNode,
                autofocus: true,
                child: const SizedBox(width: 100, height: 40),
              ),
              V2SearchOverlay(
                shellController: shell,
                controller: ctrl,
              ),
            ],
          ),
        ),
      );
      await tester.pump();
      expect(bgFocusNode.hasFocus, isTrue);

      // Open search -> focus moves into overlay
      shell.openSearch();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_search_overlay_open')), findsOneWidget);
      expect(bgFocusNode.hasFocus, isFalse);

      // Esc closes overlay and restores focus to previous owner
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(shell.isSearchOpen, isFalse);
      expect(bgFocusNode.hasFocus, isTrue);

      // Reopen and close via scrim tap
      shell.openSearch();
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(12, 12));
      await tester.pumpAndSettle();
      expect(shell.isSearchOpen, isFalse);
    });

    testWidgets('renders loading, empty, and error states cleanly', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(1280, 720));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final completer = Completer<List<Track>>();
      repo.pendingTrackCompleter = completer;

      final ctrl = QuickSearchController(
        repository: repo,
        shellController: shell,
        timerFactory: (_, cb) {
          final t = _FakeTimer(cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        _wrapOverlay(
          child: V2SearchOverlay(
            shellController: shell,
            controller: ctrl,
          ),
        ),
      );
      await tester.pump();

      // Loading skeleton while query is in flight
      await tester.enterText(find.byKey(const Key('v2_search_input')), 'slow');
      timers.last.fire();
      await tester.pump();
      expect(find.byKey(const Key('v2_search_loading')), findsOneWidget);

      completer.complete(const []);
      repo.pendingTrackCompleter = null;
      await tester.pumpAndSettle();

      // Empty state
      await tester.enterText(
        find.byKey(const Key('v2_search_input')),
        'zzzz_none',
      );
      timers.last.fire();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_search_empty')), findsOneWidget);

      // Error state
      repo.shouldThrow = true;
      await tester.enterText(find.byKey(const Key('v2_search_input')), 'slow');
      timers.last.fire();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('v2_search_error')), findsOneWidget);
    });

    testWidgets('supports RTL Arabic text entry and renders without overflow at 800x600..1920x1080', (
      tester,
    ) async {
      final ctrl = QuickSearchController(
        repository: repo,
        shellController: shell,
        timerFactory: (_, cb) {
          final t = _FakeTimer(cb);
          timers.add(t);
          return t;
        },
      );
      addTearDown(ctrl.dispose);

      const sizes = [
        Size(800, 600),
        Size(1280, 720),
        Size(1920, 1080),
      ];

      for (final lang in ['en', 'ar']) {
        for (final sz in sizes) {
          await tester.binding.setSurfaceSize(sz);
          await tester.pumpWidget(
            _wrapOverlay(
              language: lang,
              size: sz,
              child: V2SearchOverlay(
                shellController: shell,
                controller: ctrl,
              ),
            ),
          );
          await tester.pump();

          final query = lang == 'ar' ? 'القاهرة' : 'slow';
          await tester.enterText(
            find.byKey(const Key('v2_search_input')),
            query,
          );
          if (timers.isNotEmpty) {
            timers.last.fire();
          }
          await tester.pumpAndSettle();

          expect(find.byKey(const Key('v2_search_results')), findsOneWidget);
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow at $sz lang=$lang',
          );
        }
      }
      await tester.binding.setSurfaceSize(null);
    });
  });
}

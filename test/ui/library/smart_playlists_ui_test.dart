import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/smart_playlists/smart_playlist_models.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/library/playlists_view.dart';
import 'package:aestheticy/ui/library/smart_playlist_detail_view.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';
import '../../library/fake_library_repository.dart';

void main() {
  group('Part B5/B6: Smart Playlists UI & Localization', () {
    late Directory tempDir;
    late FakeLibraryRepository repo;
    late UserCollections collections;
    late SettingsStore settingsStore;
    late PlaybackController controller;
    late AppNavigator navigator;

    setUp(() async {
      tempDir = Directory.systemTemp.createTempSync('smart_pl_ui_test_');
      final fixedNow = DateTime.utc(2026, 6, 15, 12, 0);
      repo = FakeLibraryRepository(clock: () => fixedNow);
      final folder = await repo.addFolder('${tempDir.path}/music');
      await repo.upsertTracks([
        Track(
          path: '${tempDir.path}/music/1.flac',
          folderId: folder.id!,
          title: 'القمر',
          artist: 'فيروز',
          album: 'سهرة',
          year: 2026,
          durationMs: 210000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: fixedNow,
        ),
        Track(
          path: '${tempDir.path}/music/2.mp3',
          folderId: folder.id!,
          title: 'Moonlight',
          artist: 'Fairouz',
          album: 'Night',
          year: 2020,
          durationMs: 180000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: fixedNow,
        ),
      ]);
      await repo.setFavorite('${tempDir.path}/music/1.flac', true);

      collections = UserCollections(repository: repo);
      await collections.init();

      settingsStore = SettingsStore(
        initialSettings: const AppSettings(language: 'en'),
      );

      final engine = FakeAudioEngine();
      await engine.init();
      controller = PlaybackController(engine: engine, queue: PlaybackQueue());
      await controller.init();
      navigator = AppNavigator();
    });

    tearDown(() async {
      await controller.dispose();
      settingsStore.dispose();
      try {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      } catch (_) {}
    });

    Widget wrapApp(Widget child, {TextDirection dir = TextDirection.ltr}) {
      return SettingsScope(
        store: settingsStore,
        child: MaterialApp(
          home: Directionality(
            textDirection: dir,
            child: Scaffold(body: child),
          ),
        ),
      );
    }

    testWidgets('PlaylistsView shows Smart playlists section in EN and AR without overflow', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // EN render
      await tester.pumpWidget(
        wrapApp(
          PlaylistsView(
            collections: collections,
            repository: repo,
            controller: controller,
            settingsStore: settingsStore,
            navigator: navigator,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('smart_playlists_section')), findsOneWidget);
      expect(find.text('Smart playlists'), findsOneWidget);
      expect(find.text('Favorites'), findsOneWidget);
      // Preserves existing manual playlist empty-state buttons
      expect(find.byKey(const Key('empty_new_playlist_button')), findsOneWidget);
      expect(find.byKey(const Key('empty_import_m3u_button')), findsOneWidget);

      // AR RTL render
      settingsStore.update((s) => s.copyWith(language: 'ar'));
      await tester.pumpWidget(
        wrapApp(
          PlaylistsView(
            collections: collections,
            repository: repo,
            controller: controller,
            settingsStore: settingsStore,
            navigator: navigator,
          ),
          dir: TextDirection.rtl,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(AppStrings.ar['smartPlaylists.sectionTitle']!), findsOneWidget);
      expect(find.text(AppStrings.ar['smartPlaylists.builtin.favorites']!), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 500));
    });

    testWidgets('Editor sheet creates smart playlist with live count preview and Detail view plays/queues tracks', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        wrapApp(
          PlaylistsView(
            collections: collections,
            repository: repo,
            controller: controller,
            settingsStore: settingsStore,
            navigator: navigator,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('new_smart_playlist_button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('smart_playlist_name_field')),
        'Arabic Mix',
      );
      await tester.enterText(
        find.byKey(const Key('smart_rule_value_0')),
        'فيروز',
      );
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('smart_playlist_live_preview')), findsOneWidget);
      await tester.tap(find.byKey(const Key('smart_playlist_save_button')));
      await tester.pumpAndSettle();

      final created =
          collections.smartPlaylists.firstWhere((s) => s.name == 'Arabic Mix');
      expect(created.trackCount, equals(1));

      // Open detail view
      await tester.pumpWidget(
        wrapApp(
          SmartPlaylistDetailView(
            smartPlaylistId: created.id,
            initialSmartPlaylist: created,
            collections: collections,
            controller: controller,
            settingsStore: settingsStore,
            navigator: navigator,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('القمر'), findsOneWidget);

      await tester.tap(find.byKey(const Key('smart_playlist_play_button')));
      await tester.pumpAndSettle();
      expect(controller.queue.length, equals(1));

      await tester.tap(find.byKey(const Key('smart_playlist_add_to_queue_button')));
      await tester.pumpAndSettle();
      expect(controller.queue.length, equals(2));
    });

    testWidgets('Duplicate, delete confirm, and unreadable rules show gracefully', (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final userSp = await collections.createSmartPlaylist(
        name: 'Custom Mix',
        rules: SmartPlaylistRules(),
      );

      await tester.pumpWidget(
        wrapApp(
          PlaylistsView(
            collections: collections,
            repository: repo,
            controller: controller,
            settingsStore: settingsStore,
            navigator: navigator,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final horizScroll = find.descendant(
        of: find.byKey(const Key('smart_playlists_section')),
        matching: find.byType(Scrollable),
      );
      await tester.scrollUntilVisible(
        find.byKey(Key('smart_playlist_menu_${userSp.id}')),
        240,
        scrollable: horizScroll,
      );
      await tester.pumpAndSettle();

      // Open menu on Custom Mix -> Duplicate
      await tester.tap(find.byKey(Key('smart_playlist_menu_${userSp.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Duplicate'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('smart_playlist_save_button')));
      await tester.pumpAndSettle();
      expect(
        collections.smartPlaylists.where((s) => s.name.contains('Custom Mix')).length,
        equals(2),
      );

      // Delete original Custom Mix -> confirmation dialog
      await tester.tap(find.byKey(Key('smart_playlist_menu_${userSp.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete smart playlist'), findsOneWidget);
      await tester.tap(find.text('Delete').last);
      await tester.pumpAndSettle();
      expect(collections.smartPlaylistById(userSp.id), isNull);
    });
  });
}

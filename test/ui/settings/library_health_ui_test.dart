import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/library/folder_availability_scope.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/settings/widgets/settings_library_health_section.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';

void main() {
  group('Settings v3 watchLibraryFolders migration & Library Health UI', () {
    test('SettingsStore migrates v2 settings to v3 with watchLibraryFolders default ON',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('qw2a_settings_v3_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final settingsFile = File(p.join(tempDir.path, 'ui_settings.json'));
      settingsFile.writeAsStringSync(
        jsonEncode({
          'schemaVersion': 2,
          'language': 'en',
          'openFilesBehavior': 'addToQueue',
          'startMinimized': true,
        }),
      );

      final store = SettingsStore(directory: tempDir);
      addTearDown(store.dispose);
      await store.init();

      expect(store.settings.watchLibraryFolders, isTrue);
      expect(store.settings.openFilesBehavior, equals('addToQueue'));
      expect(store.settings.startMinimized, isTrue);

      store.update((s) => s.copyWith(watchLibraryFolders: false));
      await store.flush();

      final reloaded = SettingsStore(directory: tempDir);
      addTearDown(reloaded.dispose);
      await reloaded.init();
      expect(reloaded.settings.watchLibraryFolders, isFalse);
    });

    testWidgets(
      'Library health shows folder statuses, Rescan, Remove missing confirmation, watch toggle, and 200-row pagination',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final tempDir = Directory.systemTemp.createTempSync('qw2a_health_ui_');
        addTearDown(() {
          if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        });

        final availDir = Directory(p.join(tempDir.path, 'avail'))..createSync();
        final unavailPath = p.join(tempDir.path, 'unavail_drive');

        final repo = SqliteLibraryRepository.inMemory();
        addTearDown(repo.close);

        final f1 = await repo.addFolder(availDir.path);
        final f2 = await repo.addFolder(unavailPath);
        await repo.markFolderScanned(f1.id!, DateTime.utc(2026, 11, 29, 10, 30));

        // 205 missing tracks in f1 + 2 tracks in unavailable f2.
        final tracks = <Track>[
          for (var i = 0; i < 205; i++)
            Track(
              path: p.join(availDir.path, 'missing_$i.mp3'),
              folderId: f1.id!,
              title: 'Missing $i',
              artist: 'Artist',
              durationMs: 120000,
              mtimeMs: 1,
              sizeBytes: 100,
              addedAt: DateTime.utc(2026, 11, 20),
            ),
          Track(
            path: p.join(unavailPath, 'offline_1.mp3'),
            folderId: f2.id!,
            title: 'Offline 1',
            artist: 'Artist',
            durationMs: 120000,
            mtimeMs: 1,
            sizeBytes: 100,
            addedAt: DateTime.utc(2026, 11, 20),
          ),
          Track(
            path: p.join(unavailPath, 'offline_2.mp3'),
            folderId: f2.id!,
            title: 'Offline 2',
            artist: 'Artist',
            durationMs: 120000,
            mtimeMs: 1,
            sizeBytes: 100,
            addedAt: DateTime.utc(2026, 11, 20),
          ),
        ];
        await repo.upsertTracks(tracks);

        final availability = FolderAvailabilityService(
          probe: (path) => path == availDir.path,
        );
        addTearDown(availability.dispose);
        await availability.checkAll([f1, f2]);

        final scanService = ScanService(
          repository: repo,
          availabilityService: availability,
          scanner: LibraryScanner(
            repository: repo,
            coversDirectory: p.join(tempDir.path, 'covers'),
            availabilityService: availability,
          ),
        );
        addTearDown(scanService.dispose);

        final settingsStore = SettingsStore();
        addTearDown(settingsStore.dispose);
        final engine = FakeAudioEngine();
        addTearDown(engine.dispose);
        final artistNameStore = ArtistNameStore();
        addTearDown(artistNameStore.dispose);
        final navigator = AppNavigator();

        await tester.pumpWidget(
          MaterialApp(
            home: SettingsScope(
              store: settingsStore,
              child: FolderAvailabilityScope(
                service: availability,
                child: Scaffold(
                  body: SettingsView(
                    engine: engine,
                    repository: repo,
                    settingsStore: settingsStore,
                    navigator: navigator,
                    audioSettingsApplier: AudioSettingsApplier(
                      engine: engine,
                      settingsStore: settingsStore,
                    ),
                    artistNameStore: artistNameStore,
                    scanService: scanService,
                    availabilityService: availability,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Scroll ListView down to Library Health section.
        final settingsScrollable = find
            .descendant(
              of: find.byType(SettingsView),
              matching: find.byType(Scrollable),
            )
            .first;
        final watchSwitch = find.byKey(const Key('settings_watch_folders_switch'));
        await tester.scrollUntilVisible(
          watchSwitch,
          300,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();
        expect(settingsStore.settings.watchLibraryFolders, isTrue);
        await tester.tap(watchSwitch);
        await tester.pumpAndSettle();
        expect(settingsStore.settings.watchLibraryFolders, isFalse);

        final f1Status = find.byKey(Key('library_health_status_${f1.id!}'));
        await tester.scrollUntilVisible(
          f1Status,
          200,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();
        expect(f1Status, findsOneWidget);
        expect(find.byKey(Key('library_health_status_${f2.id!}')), findsOneWidget);
        expect(find.text('Available'), findsOneWidget);
        expect(find.text('Unavailable'), findsOneWidget);
        expect(find.byKey(Key('library_health_rescan_${f1.id!}')), findsOneWidget);
        expect(find.byKey(Key('library_health_remove_missing_${f2.id!}')), findsNothing);

        // Missing files list is bounded to 200 initially with Show more button.
        final row199 = find.byKey(const Key('library_health_missing_row_199'));
        await tester.scrollUntilVisible(
          row199,
          400,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();
        expect(row199, findsOneWidget);
        expect(find.byKey(const Key('library_health_missing_row_200')), findsNothing);

        final showMoreBtn =
            find.byKey(const Key('library_health_show_more_button'));
        await tester.scrollUntilVisible(
          showMoreBtn,
          300,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(showMoreBtn);
        await tester.pumpAndSettle();

        final row204 = find.byKey(const Key('library_health_missing_row_204'));
        await tester.scrollUntilVisible(
          row204,
          300,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();
        expect(row204, findsOneWidget);
        expect(find.byKey(const Key('library_health_show_more_button')), findsNothing);

        // Scroll back up to Folder 1 Remove missing tracks button (database only).
        final removeMissingBtn =
            find.byKey(Key('library_health_remove_missing_${f1.id!}'));
        await tester.scrollUntilVisible(
          removeMissingBtn,
          -400,
          scrollable: settingsScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(removeMissingBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('205 tracks are missing. Remove them from the library?'),
          findsOneWidget,
        );
        expect(
          find.text('Database only — audio files on disk are never deleted.'),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('library_health_remove_confirm_button')),
        );
        await tester.pumpAndSettle();

        // Only the 2 unavailable folder tracks remain in DB.
        expect(await repo.trackCount(), equals(2));
        expect(
          find.byType(SettingsLibraryHealthControls),
          findsOneWidget,
        );

        // Clean up periodic availability timer and debounced settings timer before exit.
        availability.dispose();
        await settingsStore.flush();
        await tester.pumpWidget(const SizedBox.shrink());
      },
    );
  });
}

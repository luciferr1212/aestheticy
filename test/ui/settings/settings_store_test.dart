import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/diagnostics/app_logger.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

import '../../helpers/wait_for.dart';

void main() {
  group('SettingsStore & AppSettings Tests', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('aestheticy_settings_test_');
    });

    tearDown(() async {
      if (tempDir.existsSync()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('defaults on missing file', () async {
      final store = SettingsStore(directory: tempDir);
      await store.init();

      expect(store.settings.language, equals('en'));
      expect(store.settings.userName, isEmpty);
      expect(store.settings.glassQuality, equals(GlassQuality.full));
      expect(store.settings.reduceMotion, isFalse);
      expect(store.settings.sidebarCompact, isFalse);
      expect(store.settings.libraryViewMode, equals('square'));
      expect(store.settings.albumSort, equals('recentlyAdded'));
      expect(store.settings.albumsSortReversed, isTrue);
      expect(store.settings.trackSort, equals('title'));
      expect(store.settings.fullScreenGlassShapes, isTrue);
      expect(store.settings.arabicNumerals, isFalse);
      expect(store.settings.textScale, equals('normal'));
      expect(store.settings.uiFont, equals('system'));
      expect(store.settings.artistNameMode, equals('followLanguage'));
      expect(store.settings.outputDeviceId, equals('auto'));
      expect(store.settings.exclusiveMode, isFalse);
      expect(store.settings.replayGainMode, equals('off'));
      expect(store.settings.replayGainPreampDb, equals(0.0));
      expect(store.settings.mediaControls, isTrue);
      expect(store.settings.preventSleepWhilePlaying, isTrue);
      expect(store.settings.closeBehavior, equals('quit'));
      expect(store.settings.lyricsSource, equals('localThenOnline'));
      expect(store.settings.lyricsHighlight, equals('word'));
      expect(store.settings.showLyricsInFullScreen, isTrue);
      expect(store.settings.seekStepSeconds, equals(2));
      expect(store.settings.miniPlayerShape, equals('wide'));
      expect(store.settings.miniPlayerPosition, equals('bottomRight'));
      expect(store.settings.miniPlayerAlwaysOnTop, isTrue);
      expect(store.settings.miniPlayerLastX, isNull);
      expect(store.settings.miniPlayerLastY, isNull);
      expect(store.settings.miniPlayerShowLyrics, isFalse);
      expect(store.settings.smoothTransitions, isTrue);

      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      expect(file.existsSync(), isFalse);
      store.dispose();
    });

    test('round trip serialization preserves values', () async {
      final store1 = SettingsStore(directory: tempDir);
      await store1.init();

      store1.update((s) => s.copyWith(
            language: 'ar',
            userName: 'mido',
            glassQuality: GlassQuality.full,
            reduceMotion: true,
            sidebarCompact: true,
            libraryViewMode: 'wide',
            albumSort: 'title',
            albumsSortReversed: true,
            trackSort: 'artist',
            fullScreenGlassShapes: false,
            arabicNumerals: true,
            textScale: 'large',
            uiFont: 'Cairo',
            artistNameMode: 'alwaysArabic',
            outputDeviceId: 'device-123',
            exclusiveMode: true,
            replayGainMode: 'track',
            replayGainPreampDb: 4.5,
            mediaControls: false,
            preventSleepWhilePlaying: false,
            closeBehavior: 'tray',
            lyricsSource: 'onlineThenLocal',
            lyricsHighlight: 'line',
            showLyricsInFullScreen: false,
            seekStepSeconds: 5,
            miniPlayerShape: 'square',
            miniPlayerPosition: 'remember',
            miniPlayerAlwaysOnTop: false,
            miniPlayerLastX: 250.0,
            miniPlayerLastY: 180.0,
            miniPlayerShowLyrics: true,
            smoothTransitions: false,
          ));
      await store1.flush();
      store1.dispose();

      // Read back in new store instance
      final store2 = SettingsStore(directory: tempDir);
      await store2.init();

      expect(store2.settings.language, equals('ar'));
      expect(store2.settings.userName, equals('mido'));
      expect(store2.settings.glassQuality, equals(GlassQuality.full));
      expect(store2.settings.reduceMotion, isTrue);
      expect(store2.settings.sidebarCompact, isTrue);
      expect(store2.settings.libraryViewMode, equals('wide'));
      expect(store2.settings.albumSort, equals('title'));
      expect(store2.settings.albumsSortReversed, isTrue);
      expect(store2.settings.trackSort, equals('artist'));
      expect(store2.settings.fullScreenGlassShapes, isFalse);
      expect(store2.settings.arabicNumerals, isTrue);
      expect(store2.settings.textScale, equals('large'));
      expect(store2.settings.uiFont, equals('Cairo'));
      expect(store2.settings.artistNameMode, equals('alwaysArabic'));
      expect(store2.settings.outputDeviceId, equals('device-123'));
      expect(store2.settings.exclusiveMode, isTrue);
      expect(store2.settings.replayGainMode, equals('track'));
      expect(store2.settings.replayGainPreampDb, equals(4.5));
      expect(store2.settings.mediaControls, isFalse);
      expect(store2.settings.preventSleepWhilePlaying, isFalse);
      expect(store2.settings.closeBehavior, equals('tray'));
      expect(store2.settings.lyricsSource, equals('onlineThenLocal'));
      expect(store2.settings.lyricsHighlight, equals('line'));
      expect(store2.settings.showLyricsInFullScreen, isFalse);
      expect(store2.settings.seekStepSeconds, equals(5));
      expect(store2.settings.miniPlayerShape, equals('square'));
      expect(store2.settings.miniPlayerPosition, equals('remember'));
      expect(store2.settings.miniPlayerAlwaysOnTop, isFalse);
      expect(store2.settings.miniPlayerLastX, equals(250.0));
      expect(store2.settings.miniPlayerLastY, equals(180.0));
      expect(store2.settings.miniPlayerShowLyrics, isTrue);
      expect(store2.settings.smoothTransitions, isFalse);
      store2.dispose();
    });

    test('mini player invalid values fall back to defaults in fromJson', () {
      final json = <String, Object?>{
        'miniPlayerShape': 'invalid_shape',
        'miniPlayerPosition': 'unknown_pos',
        'miniPlayerAlwaysOnTop': 'not_a_bool',
        'miniPlayerLastX': 'not_a_num',
        'miniPlayerLastY': null,
        'miniPlayerShowLyrics': 'yes',
        'smoothTransitions': 'nope',
      };

      final settings = AppSettings.fromJson(json);
      expect(settings.miniPlayerShape, equals('wide'));
      expect(settings.miniPlayerPosition, equals('bottomRight'));
      expect(settings.miniPlayerAlwaysOnTop, isTrue);
      expect(settings.miniPlayerLastX, isNull);
      expect(settings.miniPlayerLastY, isNull);
      expect(settings.miniPlayerShowLyrics, isFalse);
      expect(settings.smoothTransitions, isTrue);
    });

    test('mini player copyWith updates fields properly', () {
      const initial = AppSettings();
      final updated = initial.copyWith(
        miniPlayerShape: 'square',
        miniPlayerPosition: 'topCenter',
        miniPlayerAlwaysOnTop: false,
        miniPlayerLastX: 120.0,
        miniPlayerLastY: 240.0,
        miniPlayerShowLyrics: true,
        smoothTransitions: false,
      );

      expect(updated.miniPlayerShape, equals('square'));
      expect(updated.miniPlayerPosition, equals('topCenter'));
      expect(updated.miniPlayerAlwaysOnTop, isFalse);
      expect(updated.miniPlayerLastX, equals(120.0));
      expect(updated.miniPlayerLastY, equals(240.0));
      expect(updated.miniPlayerShowLyrics, isTrue);
      expect(updated.smoothTransitions, isFalse);
    });

    test('corrupt JSON falls back to defaults and creates .bad file', () async {
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString('{ "language": "ar", INVALID_JSON_BODY ...');

      final store = SettingsStore(directory: tempDir);
      await store.init();

      // Returns defaults
      expect(store.settings.language, equals('en'));
      expect(store.settings.glassQuality, equals(GlassQuality.full));

      // Bad file was created with timestamped quarantine name and original replaced
      final badFiles = tempDir
          .listSync()
          .whereType<File>()
          .where((f) => RegExp(r'ui_settings\.json\.bad-\d{8}-\d{6}(?:-\d+)?$').hasMatch(f.path))
          .toList();
      expect(badFiles, hasLength(1));
      store.dispose();
    });

    test('invalid enum value falls back to default for that field only', () async {
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString(jsonEncode({
        'language': 'ar',
        'glassQuality': 'ultra_neon_4k', // invalid enum
        'libraryViewMode': 'invalid_mode', // invalid mode
        'albumSort': 'invalid_album_sort',
        'trackSort': 'invalid_track_sort',
        'textScale': 'huge',
        'artistNameMode': 'invalid_artist_mode',
        'replayGainMode': 'super_boost',
        'replayGainPreampDb': 99.9,
        'userName': 'Hani',
        'mediaControls': 'invalid_bool',
        'preventSleepWhilePlaying': 123,
        'closeBehavior': 'hibernate',
        'lyricsSource': 'invalid_source',
        'lyricsHighlight': 'paragraph',
        'showLyricsInFullScreen': 'not_a_bool',
        'seekStepSeconds': 42,
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();

      expect(store.settings.language, equals('ar'));
      expect(store.settings.userName, equals('Hani'));
      // Invalid fields fell back to default
      expect(store.settings.glassQuality, equals(GlassQuality.full));
      expect(store.settings.libraryViewMode, equals('square'));
      expect(store.settings.albumSort, equals('recentlyAdded'));
      expect(store.settings.albumsSortReversed, isTrue);
      expect(store.settings.trackSort, equals('title'));
      expect(store.settings.fullScreenGlassShapes, isTrue);
      expect(store.settings.arabicNumerals, isFalse);
      expect(store.settings.textScale, equals('normal'));
      expect(store.settings.uiFont, equals('system'));
      expect(store.settings.artistNameMode, equals('followLanguage'));
      expect(store.settings.outputDeviceId, equals('auto'));
      expect(store.settings.exclusiveMode, isFalse);
      expect(store.settings.replayGainMode, equals('off'));
      expect(store.settings.replayGainPreampDb, equals(15.0)); // clamped to 15.0
      expect(store.settings.mediaControls, isTrue);
      expect(store.settings.preventSleepWhilePlaying, isTrue);
      expect(store.settings.closeBehavior, equals('quit'));
      expect(store.settings.lyricsSource, equals('localThenOnline'));
      expect(store.settings.lyricsHighlight, equals('word'));
      expect(store.settings.showLyricsInFullScreen, isTrue);
      expect(store.settings.seekStepSeconds, equals(2));
      expect(store.settings.miniPlayerShape, equals('wide'));
      expect(store.settings.miniPlayerPosition, equals('bottomRight'));
      expect(store.settings.miniPlayerAlwaysOnTop, isTrue);
      expect(store.settings.miniPlayerLastX, isNull);
      expect(store.settings.miniPlayerLastY, isNull);
      expect(store.settings.miniPlayerShowLyrics, isFalse);
      expect(store.settings.smoothTransitions, isTrue);
      store.dispose();
    });

    test('replayGainPreampDb clamps values to [-15.0, 15.0]', () {
      const lower = AppSettings(replayGainPreampDb: -30.0);
      expect(lower.replayGainPreampDb, equals(-15.0));

      const upper = AppSettings(replayGainPreampDb: 30.0);
      expect(upper.replayGainPreampDb, equals(15.0));

      final copiedLower = const AppSettings().copyWith(replayGainPreampDb: -20.0);
      expect(copiedLower.replayGainPreampDb, equals(-15.0));

      final copiedUpper = const AppSettings().copyWith(replayGainPreampDb: 25.0);
      expect(copiedUpper.replayGainPreampDb, equals(15.0));
    });

    test('debounce collapses rapid updates and atomic write leaves no .tmp file', () async {
      final store = SettingsStore(directory: tempDir);
      await store.init();

      // Fire 5 updates rapidly
      for (int i = 0; i < 5; i++) {
        store.update((s) => s.copyWith(userName: 'user_$i'));
      }

      // Wait 100ms (less than 400ms debounce)
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      // File not written yet
      expect(file.existsSync(), isFalse);

      // Now flush
      await store.flush();
      await waitFor(() => file.existsSync());
      expect(file.existsSync(), isTrue);

      final content = await file.readAsString();
      expect(content, contains('user_4'));

      // Verify no .tmp file remains
      final tmpFile = File(p.join(tempDir.path, 'ui_settings.json.tmp'));
      expect(tmpFile.existsSync(), isFalse);

      store.dispose();
    });

    test('bindGlassController synchronizes quality and reduceMotion', () async {
      final store = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          glassQuality: GlassQuality.off,
          reduceMotion: true,
        ),
      );
      final controller = GlassController();

      store.bindGlassController(controller);
      expect(controller.quality, equals(GlassQuality.off));
      expect(controller.reduceMotion, isTrue);

      store.update((s) => s.copyWith(
            glassQuality: GlassQuality.full,
            reduceMotion: false,
          ));
      expect(controller.quality, equals(GlassQuality.full));
      expect(controller.reduceMotion, isFalse);

      store.dispose();
    });

    test('transitionSmoothness defaults to smooth for new users', () {
      const settings = AppSettings();
      expect(settings.transitionSmoothness, equals('smooth'));
      expect(settings.smoothTransitions, isTrue);
      expect(settings.fadeProfile, equals(FadeProfile.smooth));
    });

    test('migration: old boolean smoothTransitions maps true to smooth and false to off', () {
      final jsonTrue = <String, Object?>{
        'smoothTransitions': true,
      };
      final migratedTrue = AppSettings.fromJson(jsonTrue);
      expect(migratedTrue.transitionSmoothness, equals('smooth'));
      expect(migratedTrue.smoothTransitions, isTrue);
      expect(migratedTrue.fadeProfile, equals(FadeProfile.smooth));

      final jsonFalse = <String, Object?>{
        'smoothTransitions': false,
      };
      final migratedFalse = AppSettings.fromJson(jsonFalse);
      expect(migratedFalse.transitionSmoothness, equals('off'));
      expect(migratedFalse.smoothTransitions, isFalse);
      expect(migratedFalse.fadeProfile, equals(FadeProfile.off));
    });

    test('transitionSmoothness tolerant fallback on invalid values', () {
      final jsonUnknown = <String, Object?>{
        'transitionSmoothness': 'hyper_speed',
      };
      final settingsUnknown = AppSettings.fromJson(jsonUnknown);
      expect(settingsUnknown.transitionSmoothness, equals('smooth'));

      const invalidConstructor = AppSettings(
        transitionSmoothness: 'invalid_mode',
      );
      expect(invalidConstructor.transitionSmoothness, equals('smooth'));
    });

    test('round trip writes both transitionSmoothness and smoothTransitions keys', () async {
      final store1 = SettingsStore(directory: tempDir);
      await store1.init();
      store1.update((s) => s.copyWith(transitionSmoothness: 'soft'));
      await store1.flush();
      store1.dispose();

      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      final raw = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      expect(raw['transitionSmoothness'], equals('soft'));
      expect(raw['smoothTransitions'], isTrue);

      final store2 = SettingsStore(directory: tempDir);
      await store2.init();
      expect(store2.settings.transitionSmoothness, equals('soft'));
      expect(store2.settings.smoothTransitions, isTrue);
      expect(store2.settings.fadeProfile, equals(FadeProfile.soft));

      store2.update((s) => s.copyWith(transitionSmoothness: 'off'));
      await store2.flush();
      final rawOff = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      expect(rawOff['transitionSmoothness'], equals('off'));
      expect(rawOff['smoothTransitions'], isFalse);
      expect(store2.settings.fadeProfile, equals(FadeProfile.off));
      store2.dispose();
    });

    test('v5 to v6 migration adds reduceEffectsOnBattery default ON and preserves unknown keys', () async {
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString(jsonEncode({
        'schemaVersion': 5,
        'language': 'ar',
        'glassQuality': 'full',
        'repairLegacyTagEncoding': false,
        'futureUnknownKey': 'keep_me',
        'nestedUnknown': {'count': 7},
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();

      expect(store.settings.language, equals('ar'));
      expect(store.settings.glassQuality, equals(GlassQuality.full));
      expect(store.settings.repairLegacyTagEncoding, isFalse);
      expect(store.settings.reduceEffectsOnBattery, isTrue);

      store.update((s) => s.copyWith(reduceEffectsOnBattery: false));
      await store.flush();

      final saved = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      expect(saved['schemaVersion'], equals(SettingsStore.currentSchemaVersion));
      expect(saved['reduceEffectsOnBattery'], isFalse);
      expect(saved['futureUnknownKey'], equals('keep_me'));
      expect(saved['nestedUnknown'], equals({'count': 7}));

      store.dispose();
    });

    test('v6 to v7 migration adds empty shortcutOverrides and preserves unknown keys', () async {
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString(jsonEncode({
        'schemaVersion': 6,
        'language': 'ar',
        'reduceEffectsOnBattery': false,
        'futureUnknownKey': 'keep_me_v7',
        'nestedUnknown': {'flag': true},
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();

      expect(store.settings.language, equals('ar'));
      expect(store.settings.reduceEffectsOnBattery, isFalse);
      expect(store.settings.shortcutOverrides, isEmpty);
      expect(store.shortcutRegistry.hasAnyOverride, isFalse);

      store.update((s) => s.copyWith(
            shortcutOverrides: {
              'playback.togglePause': 'KeyP',
              'volume.mute': 'KeyM',
            },
          ));
      await store.flush();

      final saved = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      expect(saved['schemaVersion'], equals(SettingsStore.currentSchemaVersion));
      expect(
        saved['shortcutOverrides'],
        equals({
          'playback.togglePause': 'KeyP',
          'volume.mute': 'KeyM',
        }),
      );
      expect(saved['futureUnknownKey'], equals('keep_me_v7'));
      expect(saved['nestedUnknown'], equals({'flag': true}));

      final reloaded = SettingsStore(directory: tempDir);
      await reloaded.init();
      expect(
        reloaded.settings.shortcutOverrides,
        equals({
          'playback.togglePause': 'KeyP',
          'volume.mute': 'KeyM',
        }),
      );
      expect(
        reloaded.shortcutRegistry.displayLabelFor('playback.togglePause'),
        equals('P'),
      );
      expect(
        reloaded.shortcutRegistry.displayLabelFor('volume.mute'),
        equals('M'),
      );

      reloaded.dispose();
      store.dispose();
    });

    test('invalid stored shortcutOverrides are ignored safely and logged once', () async {
      final buffer = StringBuffer();
      final prevLogger = AppLogger.instance;
      AppLogger.instance = AppLogger(customSink: buffer);
      addTearDown(() => AppLogger.instance = prevLogger);

      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString(jsonEncode({
        'schemaVersion': 7,
        'shortcutOverrides': {
          'unknown.action': 'KeyP',
          'media.playPause': 'KeyZ',
          'playback.next': 'Alt+F4',
          'playback.prev': 'NotAValidKeyCombo',
          'volume.mute': 123,
          'playback.togglePause': 'KeyP',
        },
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();

      expect(store.settings.shortcutOverrides, equals({'playback.togglePause': 'KeyP'}));
      expect(store.shortcutRegistry.displayLabelFor('playback.togglePause'), equals('P'));
      expect(store.shortcutRegistry.displayLabelFor('playback.next'), equals('Ctrl + Right'));

      final lines = buffer
          .toString()
          .trim()
          .split('\n')
          .where((l) => l.contains('[Shortcuts]'))
          .toList();
      expect(lines, hasLength(5));

      store.dispose();
    });

    test('v7 to v8 migration adds update settings defaults and preserves unknown keys', () async {
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString(jsonEncode({
        'schemaVersion': 7,
        'language': 'ar',
        'shortcutOverrides': {'playback.togglePause': 'KeyP'},
        'futureUnknownKey': 'keep_me_v8',
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();

      expect(store.settings.language, equals('ar'));
      expect(store.settings.updateAutoCheckEnabled, isTrue);
      expect(store.settings.updateLastCheckMs, equals(0));
      expect(store.settings.updateSkippedVersion, isEmpty);

      store.update((s) => s.copyWith(
            updateAutoCheckEnabled: false,
            updateLastCheckMs: 1797768000000,
            updateSkippedVersion: '0.9.1+2',
          ));
      await store.flush();

      final saved = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      expect(saved['schemaVersion'], equals(SettingsStore.currentSchemaVersion));
      expect(saved['updateAutoCheckEnabled'], isFalse);
      expect(saved['updateLastCheckMs'], equals(1797768000000));
      expect(saved['updateSkippedVersion'], equals('0.9.1+2'));
      expect(saved['futureUnknownKey'], equals('keep_me_v8'));

      final reloaded = SettingsStore(directory: tempDir);
      await reloaded.init();
      expect(reloaded.settings.updateAutoCheckEnabled, isFalse);
      expect(reloaded.settings.updateLastCheckMs, equals(1797768000000));
      expect(reloaded.settings.updateSkippedVersion, equals('0.9.1+2'));

      reloaded.dispose();
      store.dispose();
    });

    test('invalid update settings values fall back to safe defaults', () {
      final parsed = AppSettings.fromJson({
        'updateAutoCheckEnabled': 'yes',
        'updateLastCheckMs': -500,
        'updateSkippedVersion': 123,
      });

      expect(parsed.updateAutoCheckEnabled, isTrue);
      expect(parsed.updateLastCheckMs, equals(0));
      expect(parsed.updateSkippedVersion, isEmpty);
    });

    test('v8 to v9 migration adds themeId and homeSections defaults and preserves unknown keys and fullScreenGlassShapes', () async {
      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString(jsonEncode({
        'schemaVersion': 8,
        'language': 'ar',
        'fullScreenGlassShapes': false,
        'updateAutoCheckEnabled': false,
        'futureUnknownKey': 'keep_me_v9',
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();

      expect(store.settings.language, equals('ar'));
      expect(store.settings.fullScreenGlassShapes, isFalse);
      expect(store.settings.updateAutoCheckEnabled, isFalse);
      expect(store.settings.themeId, equals('default'));
      expect(
        store.settings.homeSections,
        equals(const {
          'continueListening': true,
          'jumpBackIn': true,
          'recentlyAdded': true,
          'rediscover': true,
          'smartPlaylists': true,
        }),
      );

      await store.flush();
      final saved = jsonDecode(await file.readAsString()) as Map<String, Object?>;
      expect(saved['schemaVersion'], equals(9));
      expect(saved['themeId'], equals('default'));
      expect(saved['fullScreenGlassShapes'], isFalse);
      expect(
        saved['homeSections'],
        equals({
          'continueListening': true,
          'jumpBackIn': true,
          'recentlyAdded': true,
          'rediscover': true,
          'smartPlaylists': true,
        }),
      );
      expect(saved['futureUnknownKey'], equals('keep_me_v9'));

      store.dispose();
    });

    test('unknown themeId falls back to default in fromJson, constructor, and store load', () async {
      expect(
        AppSettings.fromJson({'themeId': 'neon_pink'}).themeId,
        equals('default'),
      );
      expect(
        AppSettings.fromJson({'themeId': 42}).themeId,
        equals('default'),
      );
      expect(
        const AppSettings(themeId: 'unknown').themeId,
        equals('default'),
      );
      expect(
        const AppSettings(themeId: 'dark').copyWith(themeId: 'bogus').themeId,
        equals('default'),
      );

      final file = File(p.join(tempDir.path, 'ui_settings.json'));
      await file.writeAsString(jsonEncode({
        'schemaVersion': 9,
        'themeId': 'totally_invalid_theme',
        'homeSections': {
          'continueListening': false,
          'jumpBackIn': 'not_a_bool',
          'unknownSection': false,
        },
      }));

      final store = SettingsStore(directory: tempDir);
      await store.init();
      expect(store.settings.themeId, equals('default'));
      expect(
        store.settings.homeSections,
        equals(const {
          'continueListening': false,
          'jumpBackIn': true,
          'recentlyAdded': true,
          'rediscover': true,
          'smartPlaylists': true,
        }),
      );
      store.dispose();
    });

    test('v9 themeId and homeSections round trip across all valid theme ids', () async {
      for (final themeId in AppSettings.validThemeIds) {
        final store1 = SettingsStore(directory: tempDir);
        await store1.init();

        final customSections = {
          'continueListening': false,
          'jumpBackIn': true,
          'recentlyAdded': false,
          'rediscover': true,
          'smartPlaylists': false,
        };
        store1.update((s) => s.copyWith(
              themeId: themeId,
              homeSections: customSections,
              fullScreenGlassShapes: false,
            ));
        await store1.flush();
        store1.dispose();

        final file = File(p.join(tempDir.path, 'ui_settings.json'));
        final raw = jsonDecode(await file.readAsString()) as Map<String, Object?>;
        expect(raw['schemaVersion'], equals(9));
        expect(raw['themeId'], equals(themeId));
        expect(raw['homeSections'], equals(customSections));
        expect(raw['fullScreenGlassShapes'], isFalse);

        final store2 = SettingsStore(directory: tempDir);
        await store2.init();
        expect(store2.settings.themeId, equals(themeId));
        expect(store2.settings.homeSections, equals(customSections));
        expect(store2.settings.fullScreenGlassShapes, isFalse);
        store2.dispose();
      }
    });
  });
}

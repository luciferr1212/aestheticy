import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/lyrics/lyrics_repository.dart';
import 'package:aestheticy/features/window_chrome/window_chrome.dart';
import 'package:aestheticy/main_v2_gallery.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_fakes.dart';
import 'package:aestheticy/ui_v2/gallery/gallery_registry.dart';
import 'package:aestheticy/ui_v2/gallery/v2_components_gallery.dart';
import 'package:aestheticy/ui_v2/gallery/v2_gallery_host.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_extension.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';

void main() {
  group('G1 standalone gallery static guards', () {
    test(
      'lib/main.dart and everything reachable from AestheticyApp never reference any ui_v2 gallery',
      () {
        const forbiddenTokens = [
          'ui_v2/gallery',
          'gallery_registry',
          'v2_components_gallery',
          'v2_shell_gallery',
          'v2_home_gallery_preview',
          'v2_welcome_gallery_preview',
          'v2_gallery_host',
          'main_v2_gallery',
          'V2GalleryApp',
          'V2GalleryHost',
          'kV2GalleryEntries',
        ];

        final violations = <String>[];
        for (final root in const ['lib/main.dart', 'lib/app', 'lib/ui']) {
          final file = File(root);
          if (file.existsSync()) {
            final src = file.readAsStringSync();
            for (final token in forbiddenTokens) {
              if (src.contains(token)) {
                violations.add('$root references $token');
              }
            }
            continue;
          }
          final dir = Directory(root);
          if (dir.existsSync()) {
            for (final entity in dir.listSync(recursive: true)) {
              if (entity is! File || !entity.path.endsWith('.dart')) continue;
              final rel = entity.path.replaceAll('\\', '/');
              final src = entity.readAsStringSync();
              for (final token in forbiddenTokens) {
                if (src.contains(token)) {
                  violations.add('$rel references $token');
                }
              }
            }
          }
        }

        expect(violations, isEmpty, reason: violations.join('\n'));
      },
    );

    test(
      'lib/main_v2_gallery.dart is the ONLY importer of gallery_registry outside lib/ui_v2/gallery and test/',
      () {
        final libDir = Directory('lib');
        expect(libDir.existsSync(), isTrue);

        final importRegistryPattern = RegExp(
          r'''^\s*import\s+['"][^'"]*gallery_registry\.dart['"]''',
          multiLine: true,
        );
        final importAnyGalleryPattern = RegExp(
          r'''^\s*import\s+['"][^'"]*ui_v2/gallery/[^'"]*['"]''',
          multiLine: true,
        );

        final registryImporters = <String>[];
        final otherGalleryImporters = <String>[];

        for (final entity in libDir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final rel = entity.path.replaceAll('\\', '/');
          if (rel.startsWith('lib/ui_v2/gallery/')) continue;

          final src = entity.readAsStringSync();
          if (importRegistryPattern.hasMatch(src)) {
            registryImporters.add(rel);
          }
          if (rel != 'lib/main_v2_gallery.dart' &&
              importAnyGalleryPattern.hasMatch(src)) {
            otherGalleryImporters.add(rel);
          }
        }

        expect(
          registryImporters,
          equals(['lib/main_v2_gallery.dart']),
          reason:
              'Only lib/main_v2_gallery.dart may import gallery_registry.dart outside lib/ui_v2/gallery/ and test/.',
        );
        expect(
          otherGalleryImporters,
          isEmpty,
          reason:
              'No production lib/ file other than lib/main_v2_gallery.dart may import lib/ui_v2/gallery/: $otherGalleryImporters',
        );
      },
    );

    test(
      'main_v2_gallery.dart and lib/ui_v2/gallery/ use no real audio/DB/bootstrap services or forbidden literals',
      () {
        final files = <File>[
          File('lib/main_v2_gallery.dart'),
          ...Directory('lib/ui_v2/gallery')
              .listSync(recursive: true)
              .whereType<File>()
              .where((f) => f.path.endsWith('.dart')),
        ];

        final hexPattern = RegExp(r'\bColor\s*\(\s*0x|\bColor\.from');
        final colorsPattern =
            RegExp(r'\bColors\.(?!transparent\b)[a-zA-Z_][a-zA-Z0-9_]*');
        final forbiddenPatterns = <String, RegExp>{
          'mpv_audio_kit': RegExp(r'package:mpv_audio_kit/'),
          'MpvAudioEngine': RegExp(r'\bMpvAudioEngine\b'),
          'sqlite3': RegExp(r'package:sqlite3/'),
          'SqliteLibraryRepository': RegExp(r'\bSqliteLibraryRepository\b'),
          'AppBootstrap': RegExp(r'\bAppBootstrap\b'),
          'AestheticyApp': RegExp(r'\bAestheticyApp\b'),
          'path_provider': RegExp(r'package:path_provider/'),
          'getApplicationSupportDirectory':
              RegExp(r'\bgetApplicationSupportDirectory\b'),
          'window_manager': RegExp(r'package:window_manager/'),
          'applyV2WindowChrome': RegExp(r'\bapplyV2WindowChrome\b'),
          'LogicalKeyboardKey': RegExp(r'\bLogicalKeyboardKey\b'),
        };

        final violations = <String>[];
        for (final file in files) {
          expect(file.existsSync(), isTrue, reason: 'Missing ${file.path}');
          final rel = file.path.replaceAll('\\', '/');
          final raw = file.readAsStringSync();
          final src = raw
              .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), ' ')
              .replaceAll(RegExp(r'//.*$', multiLine: true), '');

          if (raw.split('\n').length >= 1000) {
            violations.add('$rel exceeds 1000-line budget');
          }
          if (hexPattern.hasMatch(src)) {
            violations.add('$rel contains raw Color/hex literal');
          }
          if (colorsPattern.hasMatch(src)) {
            violations.add('$rel contains non-transparent Colors.*');
          }
          for (final entry in forbiddenPatterns.entries) {
            if (entry.value.hasMatch(src)) {
              violations.add('$rel references forbidden ${entry.key}');
            }
          }
        }

        expect(violations, isEmpty, reason: violations.join('\n'));
      },
    );

    test(
      '.github/workflows/v2-gallery.yml is manual-only, read-only, secret-free, and matches Flutter setup',
      () {
        final workflow = File('.github/workflows/v2-gallery.yml');
        expect(workflow.existsSync(), isTrue);
        final content = workflow.readAsStringSync();

        // Trigger must be workflow_dispatch only.
        expect(content, contains('workflow_dispatch:'));
        expect(
          RegExp(r'^\s*push\s*:', multiLine: true).hasMatch(content),
          isFalse,
          reason: 'v2-gallery.yml must not have push triggers',
        );
        expect(
          RegExp(r'^\s*pull_request\s*:', multiLine: true).hasMatch(content),
          isFalse,
          reason: 'v2-gallery.yml must not have pull_request triggers',
        );

        // Read-only permissions and zero secret references.
        expect(content, contains('contents: read'));
        expect(content, isNot(contains('contents: write')));
        expect(content, isNot(contains('secrets.')));
        expect(content, isNot(contains('gh release')));

        // Same Windows Flutter setup as build-windows.yml.
        expect(content, contains('runs-on: windows-latest'));
        final unzipIdx = content.indexOf('- name: Install unzip');
        final flutterIdx = content.indexOf('uses: subosito/flutter-action@v2');
        expect(unzipIdx, greaterThan(-1));
        expect(flutterIdx, greaterThan(unzipIdx));
        expect(content, contains('choco install unzip -y --no-progress'));
        expect(content, contains("flutter-version: '3.47.9'"));
        expect(content, contains('flutter pub get'));
        expect(
          content,
          contains(
            'flutter build windows --release -t lib/main_v2_gallery.dart',
          ),
        );
        expect(content, contains('build/windows/x64/runner/Release'));
        expect(content, contains('Compress-Archive'));
        expect(content, contains('uses: actions/upload-artifact@v4'));
        expect(content, contains('retention-days: 7'));
      },
    );
  });

  group('G1 gallery host, fakes, and window configuration', () {
    testWidgets(
      'V2GalleryHost allows rendering when debugModeOverride is false, and blocks without host',
      (tester) async {
        bool? allowedWithoutHost;
        bool? allowedWithHost;

        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Builder(
              builder: (context) {
                allowedWithoutHost = V2GalleryHost.isAllowed(
                  context,
                  debugModeOverride: false,
                );
                return const SizedBox.shrink();
              },
            ),
          ),
        );
        expect(allowedWithoutHost, isFalse);

        await tester.pumpWidget(
          V2GalleryHost(
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Builder(
                builder: (context) {
                  allowedWithHost = V2GalleryHost.isAllowed(
                    context,
                    debugModeOverride: false,
                  );
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );
        expect(allowedWithHost, isTrue);
      },
    );

    test(
      'runV2GalleryEntry applies 1000x600 minimum window size through WindowService and mounts V2GalleryApp',
      () async {
        final fakeWindow = FakeWindowService();
        addTearDown(fakeWindow.dispose);

        Widget? launchedApp;
        await runV2GalleryEntry(
          windowService: fakeWindow,
          appRunner: (app) => launchedApp = app,
          ensureBinding: false,
        );

        expect(launchedApp, isA<V2GalleryApp>());
        expect(
          fakeWindow.calls,
          containsAllInOrder([
            'setPreventClose(false)',
            'setMinimumSize($kV2DefaultWindowMinSize)',
          ]),
        );
      },
    );

    test('in-memory gallery fakes never touch disk or path_provider', () async {
      final settings = GallerySettingsStore();
      await settings.init();
      await settings.flush();
      settings.dispose();

      final eq = GalleryEqStore();
      await eq.init();
      await eq.flush();
      eq.dispose();

      final session = GallerySessionStore();
      await session.init();
      session.writeToDiskSync();
      await session.clear();
      await session.flush();
      session.dispose();

      final offsets = GalleryLyricsOffsetStore();
      await offsets.init();
      expect(await offsets.loadOffset('gallery://track.flac'), 0);
      await offsets.setOffset('gallery://track.flac', 400);
      expect(await offsets.loadOffset('gallery://track.flac'), 400);
      await offsets.flush();
      offsets.dispose();

      final lyricsRepo = GalleryLyricsRepository();
      final found = await lyricsRepo.resolve(
        filePath: 'gallery://track.flac',
        title: 'Slow Tide',
        artist: 'Lena Marwan',
        durationMs: 252000,
        mode: 'localThenOnline',
      );
      expect(found, isA<LyricsResultFound>());
    });
  });

  group('V2GalleryApp widget tests', () {
    testWidgets(
      'pumps without real services, switches between Components and Shell galleries, all 5 themes, and EN/AR directionality',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        expect(kV2GalleryEntries.length, greaterThanOrEqualTo(2));

        await tester.pumpWidget(const V2GalleryApp());
        await tester.pump();
        expect(tester.takeException(), isNull);

        // Starts on the chooser home page with both registered gallery cards
        // and inside a V2GalleryHost (so release builds render).
        expect(find.byKey(const Key('v2_gallery_card_components')), findsOneWidget);
        expect(find.byKey(const Key('v2_gallery_card_shell')), findsOneWidget);
        final hostContext = tester.element(
          find.byKey(const Key('v2_gallery_top_bar')),
        );
        expect(V2GalleryHost.hasHost(hostContext), isTrue);
        expect(Directionality.of(hostContext), TextDirection.ltr);

        // Switch to Components gallery via card button.
        await tester.tap(find.byKey(const Key('v2_gallery_open_components')));
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(V2ComponentsGallery), findsOneWidget);

        // Switch to Shell gallery via top bar.
        await tester.tap(find.byKey(const Key('v2_gallery_nav_shell')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(tester.takeException(), isNull);
        expect(find.byType(V2ShellGallery), findsOneWidget);

        // Switch language EN -> AR (verifying RTL directionality).
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('v2_gallery_language_switcher')),
            matching: find.text('AR'),
          ),
        );
        await tester.pump();
        expect(tester.takeException(), isNull);
        final rtlContext = tester.element(
          find.byKey(const Key('v2_gallery_top_bar')),
        );
        expect(Directionality.of(rtlContext), TextDirection.rtl);

        // Switch back to EN (LTR) and exercise all 5 themes on the top switcher.
        await tester.tap(
          find.descendant(
            of: find.byKey(const Key('v2_gallery_language_switcher')),
            matching: find.text('EN'),
          ),
        );
        await tester.pump();
        expect(
          Directionality.of(
            tester.element(find.byKey(const Key('v2_gallery_top_bar'))),
          ),
          TextDirection.ltr,
        );

        for (final themeId in V2ThemeId.values) {
          final label = switch (themeId) {
            V2ThemeId.defaultTheme => 'Default',
            V2ThemeId.dark => 'Dark',
            V2ThemeId.light => 'Light',
            V2ThemeId.song => 'Following Song',
            V2ThemeId.vivid => 'Vivid',
          };
          await tester.tap(
            find.descendant(
              of: find.byKey(const Key('v2_gallery_theme_switcher')),
              matching: find.text(label),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          final tokens = V2ThemeTokens.of(
            tester.element(find.byKey(const Key('v2_gallery_top_bar'))),
          );
          expect(tokens.themeId, themeId);
        }

        // Return to gallery home chooser and verify 1000x600 has zero overflow.
        await tester.tap(find.byKey(const Key('v2_gallery_home_button')));
        await tester.pump();
        expect(find.byKey(const Key('v2_gallery_card_components')), findsOneWidget);

        await tester.binding.setSurfaceSize(const Size(1000, 600));
        await tester.pump();
        expect(tester.takeException(), isNull);
      },
    );
  });
}

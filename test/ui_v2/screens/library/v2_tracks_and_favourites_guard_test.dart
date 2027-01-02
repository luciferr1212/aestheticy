import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('P8 Tracks & Favourites static guards', () {
    const controllerFiles = [
      'lib/features/library/tracks/tracks_models.dart',
      'lib/features/library/tracks/tracks_controller.dart',
      'lib/features/library/tracks/favourites_controller.dart',
    ];

    const screenFiles = [
      'lib/ui_v2/screens/library/v2_library_header.dart',
      'lib/ui_v2/screens/library/v2_track_context_menu.dart',
      'lib/ui_v2/screens/library/v2_track_list_view.dart',
      'lib/ui_v2/screens/library/v2_tracks_screen.dart',
      'lib/ui_v2/screens/library/v2_favourites_screen.dart',
    ];

    test('controllers have zero Flutter widget/material or dart:io imports', () {
      final forbidden = RegExp(
        r'''package:flutter/(material|widgets|cupertino)\.dart|dart:io''',
      );
      final violations = <String>[];
      for (final path in controllerFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final src = file.readAsStringSync();
        if (forbidden.hasMatch(src)) {
          violations.add('$path imports forbidden UI or dart:io library');
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('no hex/Color(0x..)/Colors.*/LogicalKeyboardKey/AnimatedContainer and under line budget', () {
      final hexPattern = RegExp(r'\bColor\s*\(\s*0x|\bColor\.from');
      final colorsPattern = RegExp(
        r'\bColors\.(?!transparent\b)[a-zA-Z_][a-zA-Z0-9_]*',
      );
      final keyPattern = RegExp(r'\bLogicalKeyboardKey\b');
      final animContainerPattern = RegExp(r'\bAnimatedContainer\b');

      final violations = <String>[];
      for (final path in [...controllerFiles, ...screenFiles]) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final raw = file.readAsStringSync();
        final src = raw
            .replaceAll(RegExp(r'/\*[\s\S]*?\*/'), ' ')
            .replaceAll(RegExp(r'//.*$', multiLine: true), '');

        if (raw.split('\n').length >= 1000) {
          violations.add('$path exceeds 1000-line budget');
        }
        if (hexPattern.hasMatch(src)) {
          violations.add('$path contains raw Color/hex literal');
        }
        if (colorsPattern.hasMatch(src)) {
          violations.add('$path contains Colors.* literal');
        }
        if (keyPattern.hasMatch(src)) {
          violations.add('$path references LogicalKeyboardKey directly');
        }
        if (animContainerPattern.hasMatch(src)) {
          violations.add('$path uses AnimatedContainer');
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('legacy lib/ui and lib/main.dart never reference P8 v2 screens or gallery preview', () {
      const tokens = [
        'v2_tracks_screen',
        'v2_favourites_screen',
        'v2_tracks_gallery_preview',
        'V2TracksScreen',
        'V2FavouritesScreen',
      ];
      final violations = <String>[];
      for (final root in const ['lib/main.dart', 'lib/app', 'lib/ui']) {
        final f = File(root);
        if (f.existsSync()) {
          final src = f.readAsStringSync();
          for (final t in tokens) {
            if (src.contains(t)) violations.add('$root references $t');
          }
          continue;
        }
        final dir = Directory(root);
        if (dir.existsSync()) {
          for (final e in dir.listSync(recursive: true)) {
            if (e is! File || !e.path.endsWith('.dart')) continue;
            final src = e.readAsStringSync();
            for (final t in tokens) {
              if (src.contains(t)) {
                violations.add('${e.path.replaceAll('\\', '/')} references $t');
              }
            }
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  });
}

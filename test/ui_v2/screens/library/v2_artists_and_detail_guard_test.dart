import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  final root = Directory.current.path;

  group('P10 Artists & Artist Page static guards', () {
    const controllerFiles = [
      'lib/features/library/artists/artists_models.dart',
      'lib/features/library/artists/artists_controller.dart',
      'lib/features/library/artists/artist_detail_controller.dart',
    ];

    const screenAndGalleryFiles = [
      'lib/ui_v2/screens/library/v2_artists_screen.dart',
      'lib/ui_v2/screens/library/v2_artist_screen.dart',
      'lib/ui_v2/gallery/v2_artists_gallery_preview.dart',
    ];

    test('controllers have zero Flutter widget/material or dart:io imports', () {
      for (final rel in controllerFiles) {
        final content = File('$root/$rel').readAsStringSync();
        expect(content, isNot(contains('package:flutter/material.dart')), reason: rel);
        expect(content, isNot(contains('package:flutter/widgets.dart')), reason: rel);
        expect(content, isNot(contains('package:flutter/cupertino.dart')), reason: rel);
        expect(content, isNot(contains("import 'dart:io'")), reason: rel);
      }
    });

    test('no hex/Color(0x..)/Colors.*/LogicalKeyboardKey/AnimatedContainer and under line budget', () {
      final hexPattern = RegExp(r'Color\s*\(\s*0x');
      final colorsPattern = RegExp(r'\bColors\.(?!transparent\b)[a-zA-Z0-9_]+');

      for (final rel in [...controllerFiles, ...screenAndGalleryFiles]) {
        final file = File('$root/$rel');
        expect(file.existsSync(), isTrue, reason: 'Missing $rel');
        final content = file.readAsStringSync();
        final lineCount = content.split('\n').length;

        expect(hexPattern.hasMatch(content), isFalse, reason: 'Color(0x..) in $rel');
        expect(colorsPattern.hasMatch(content), isFalse, reason: 'Colors.* in $rel');
        expect(content, isNot(contains('LogicalKeyboardKey')), reason: 'LogicalKeyboardKey in $rel');
        expect(content, isNot(contains('AnimatedContainer')), reason: 'AnimatedContainer in $rel');
        expect(lineCount, lessThan(1000), reason: '$rel has $lineCount lines');
      }
    });

    test('legacy lib/ui and lib/main.dart never reference P10 v2 screens or gallery preview', () {
      final mainContent = File('$root/lib/main.dart').readAsStringSync();
      expect(mainContent, isNot(contains('v2_artists')));
      expect(mainContent, isNot(contains('v2_artist_screen')));

      final legacyUiDir = Directory('$root/lib/ui');
      for (final entity in legacyUiDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        expect(content, isNot(contains('v2_artists_screen')), reason: entity.path);
        expect(content, isNot(contains('v2_artist_screen')), reason: entity.path);
        expect(content, isNot(contains('v2_artists_gallery_preview')), reason: entity.path);
      }
    });
  });
}

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ui_v2 P3 component & gallery static guards', () {
    const p3ComponentFiles = <String>[
      'lib/ui_v2/components/v2_track_row.dart',
      'lib/ui_v2/components/v2_track_table_header.dart',
      'lib/ui_v2/components/v2_album_card.dart',
      'lib/ui_v2/components/v2_playlist_card.dart',
      'lib/ui_v2/components/v2_artist_card.dart',
      'lib/ui_v2/components/v2_chip_and_tabs.dart',
      'lib/ui_v2/components/v2_seek_bar.dart',
      'lib/ui_v2/components/v2_radio.dart',
      'lib/ui_v2/components/v2_section_header.dart',
      'lib/ui_v2/components/v2_scrollbar.dart',
    ];

    test('ALL of lib/ui_v2 has no hex/Color(0x..)/Colors.* (except Colors.transparent, v2_tokens.g.dart, oklch.dart) and no LogicalKeyboardKey', () {
      final root = Directory('lib/ui_v2');
      expect(root.existsSync(), isTrue);

      const colorLiteralAllowlist = <String>{
        'lib/ui_v2/tokens/generated/v2_tokens.g.dart',
        'lib/ui_v2/tokens/oklch.dart',
      };

      final hexColorPattern = RegExp(r'\bColor\s*\(\s*0x|\bColor\.from');
      final anyColorsDot = RegExp(r'\bColors\.[a-zA-Z_][a-zA-Z0-9_]*');
      final nonTransparentColors =
          RegExp(r'\bColors\.(?!transparent\b)[a-zA-Z_][a-zA-Z0-9_]*');

      final violations = <String>[];

      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final normalized = entity.path.replaceAll('\\', '/');
        final src = entity.readAsStringSync();

        if (src.contains('LogicalKeyboardKey')) {
          violations.add('$normalized references LogicalKeyboardKey');
        }
        if (src.split('\n').length >= 1000) {
          violations.add('$normalized exceeds 1000-line budget');
        }
        if (colorLiteralAllowlist.contains(normalized)) continue;

        if (hexColorPattern.hasMatch(src)) {
          violations.add('$normalized contains raw Color(...) / hex literal');
        }
        if (nonTransparentColors.hasMatch(src)) {
          violations.add('$normalized contains non-token Colors.* reference');
        }
        if (p3ComponentFiles.any(normalized.endsWith) &&
            anyColorsDot.hasMatch(src)) {
          violations.add('$normalized contains Colors.* reference');
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('P3 components are matte, presentational, under 1000 lines, and free of LogicalKeyboardKey/AppStrings', () {
      for (final path in p3ComponentFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final src = file.readAsStringSync();
        expect(src.split('\n').length, lessThan(1000), reason: path);
        expect(src.contains('LogicalKeyboardKey'), isFalse, reason: path);
        expect(src.contains('AppStrings'), isFalse, reason: path);
        expect(src.contains('BackdropFilter'), isFalse, reason: path);
        expect(src.contains('AnimatedContainer'), isFalse, reason: path);
      }
    });

    test('components gallery is gated by V2GalleryHost and not referenced by app entry points', () {
      final galleryFile = File('lib/ui_v2/gallery/v2_components_gallery.dart');
      expect(galleryFile.existsSync(), isTrue);
      final gallerySrc = galleryFile.readAsStringSync();
      expect(gallerySrc.contains('V2GalleryHost.isAllowed'), isTrue);
      expect(gallerySrc.split('\n').length, lessThan(1000));
      expect(RegExp(r'\bColor\s*\(\s*0x|\bColor\.from').hasMatch(gallerySrc),
          isFalse);
      expect(RegExp(r'\bColors\.').hasMatch(gallerySrc), isFalse);

      final hostFile = File('lib/ui_v2/gallery/v2_gallery_host.dart');
      expect(hostFile.existsSync(), isTrue);
      expect(hostFile.readAsStringSync().contains('kDebugMode'), isTrue);

      for (final root in const ['lib/main.dart', 'lib/app', 'lib/ui']) {
        final f = File(root);
        if (f.existsSync()) {
          final src = f.readAsStringSync();
          expect(
            src.contains('v2_components_gallery') ||
                src.contains('ui_v2/gallery') ||
                src.contains('gallery_registry'),
            isFalse,
            reason: '$root must not reference ui_v2 galleries',
          );
          continue;
        }
        final d = Directory(root);
        if (d.existsSync()) {
          for (final entity in d.listSync(recursive: true)) {
            if (entity is! File || !entity.path.endsWith('.dart')) continue;
            final src = entity.readAsStringSync();
            expect(
              src.contains('v2_components_gallery') ||
                  src.contains('ui_v2/gallery') ||
                  src.contains('gallery_registry'),
              isFalse,
              reason: '${entity.path} must not reference ui_v2 galleries',
            );
          }
        }
      }
    });
  });
}

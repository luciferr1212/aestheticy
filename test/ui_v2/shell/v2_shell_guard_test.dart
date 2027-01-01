import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ui_v2 P4a shell static guards', () {
    test('no hex colour literals and no Colors.* in lib/ui_v2/shell/', () {
      final dir = Directory('lib/ui_v2/shell');
      expect(dir.existsSync(), isTrue);

      final hexColorPattern = RegExp(r'\bColor\s*\(\s*0x|\bColor\.from');
      final colorsDotPattern = RegExp(r'\bColors\.[a-zA-Z_][a-zA-Z0-9_]*');

      final violations = <String>[];
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final src = entity.readAsStringSync();

        if (hexColorPattern.hasMatch(src)) {
          violations.add('$path contains raw Color(...) / hex literal');
        }
        if (colorsDotPattern.hasMatch(src)) {
          violations.add('$path contains Colors.* reference');
        }
        if (src.contains('BackdropFilter')) {
          violations.add('$path contains BackdropFilter (must be matte in P4a)');
        }
        if (src.split('\n').length >= 1000) {
          violations.add('$path exceeds 1000-line budget');
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('no LogicalKeyboardKey outside app_shortcuts files', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      const allowedFiles = {
        'lib/ui/settings/app_shortcuts.dart',
        'lib/ui/settings/shortcut_registry.dart',
      };

      final violations = <String>[];
      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (allowedFiles.contains(path)) continue;
        if (entity.readAsStringSync().contains('LogicalKeyboardKey')) {
          violations.add('$path references LogicalKeyboardKey');
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('lib/features/shell/ contains no Flutter widget imports', () {
      final dir = Directory('lib/features/shell');
      expect(dir.existsSync(), isTrue);

      final forbidden = RegExp(
        r'''import\s+['"]package:flutter/(material|widgets|cupertino)\.dart['"]''',
      );

      final violations = <String>[];
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final src = entity.readAsStringSync();
        if (forbidden.hasMatch(src)) {
          violations.add('$path imports Flutter widget library');
        }
        if (src.split('\n').length >= 1000) {
          violations.add('$path exceeds 1000-line budget');
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('v2_shell_gallery is gated by V2GalleryHost and not referenced by app entry points', () {
      final galleryFile = File('lib/ui_v2/gallery/v2_shell_gallery.dart');
      expect(galleryFile.existsSync(), isTrue);
      final src = galleryFile.readAsStringSync();
      expect(src.contains('V2GalleryHost.isAllowed'), isTrue);
      expect(src.split('\n').length, lessThan(1000));
      expect(RegExp(r'\bColor\s*\(\s*0x|\bColor\.from').hasMatch(src), isFalse);
      expect(RegExp(r'\bColors\.').hasMatch(src), isFalse);

      final hostFile = File('lib/ui_v2/gallery/v2_gallery_host.dart');
      expect(hostFile.existsSync(), isTrue);
      expect(hostFile.readAsStringSync().contains('kDebugMode'), isTrue);

      for (final root in const ['lib/main.dart', 'lib/app', 'lib/ui']) {
        final f = File(root);
        if (f.existsSync()) {
          final fileSrc = f.readAsStringSync();
          expect(
            fileSrc.contains('v2_shell_gallery') ||
                fileSrc.contains('ui_v2/gallery') ||
                fileSrc.contains('gallery_registry'),
            isFalse,
            reason: '$root must not reference ui_v2 galleries',
          );
          continue;
        }
        final d = Directory(root);
        if (d.existsSync()) {
          for (final entity in d.listSync(recursive: true)) {
            if (entity is! File || !entity.path.endsWith('.dart')) continue;
            final fileSrc = entity.readAsStringSync();
            expect(
              fileSrc.contains('v2_shell_gallery') ||
                  fileSrc.contains('ui_v2/gallery') ||
                  fileSrc.contains('gallery_registry'),
              isFalse,
              reason: '${entity.path} must not reference ui_v2 galleries',
            );
          }
        }
      }
    });
  });
}

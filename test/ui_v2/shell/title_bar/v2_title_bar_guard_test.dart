import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ui_v2 P4b title bar & window_chrome static guards', () {
    test('no hex colour literals, Colors.*, BackdropFilter, or LogicalKeyboardKey in title_bar or window_chrome', () {
      final dirs = [
        Directory('lib/ui_v2/shell/title_bar'),
        Directory('lib/features/window_chrome'),
      ];

      final hexColorPattern = RegExp(r'\bColor\s*\(\s*0x|\bColor\.from');
      final colorsDotPattern = RegExp(r'\bColors\.[a-zA-Z_][a-zA-Z0-9_]*');

      final violations = <String>[];
      for (final dir in dirs) {
        expect(dir.existsSync(), isTrue, reason: 'Missing ${dir.path}');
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
            violations.add('$path contains BackdropFilter');
          }
          if (src.contains('LogicalKeyboardKey')) {
            violations.add('$path references LogicalKeyboardKey');
          }
          if (src.split('\n').length >= 1000) {
            violations.add('$path exceeds 1000-line budget');
          }
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('lib/features/window_chrome/ contains no Flutter widget imports', () {
      final dir = Directory('lib/features/window_chrome');
      expect(dir.existsSync(), isTrue);

      final forbidden = RegExp(
        r'''import\s+['"]package:flutter/(material|widgets|cupertino)\.dart['"]''',
      );

      final violations = <String>[];
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (forbidden.hasMatch(entity.readAsStringSync())) {
          violations.add('$path imports Flutter widget library');
        }
      }

      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('applyV2WindowChrome has zero references in lib/ outside its own definition file', () {
      final libDir = Directory('lib');
      expect(libDir.existsSync(), isTrue);

      const definitionFile = 'lib/features/window_chrome/window_chrome.dart';
      final callers = <String>[];

      for (final entity in libDir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path == definitionFile) continue;
        if (entity.readAsStringSync().contains('applyV2WindowChrome')) {
          callers.add(path);
        }
      }

      expect(
        callers,
        isEmpty,
        reason:
            'applyV2WindowChrome must not be called in lib/ until P13 cutover: $callers',
      );
    });
  });
}

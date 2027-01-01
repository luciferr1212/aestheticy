import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ui_v2 P4e search overlay static guards', () {
    final hexPattern = RegExp(r'\bColor\(\s*0x[0-9a-fA-F]+\s*\)');
    final colorsDotPattern = RegExp(r'\bColors\.');
    final logicalKeyPattern = RegExp(r'\bLogicalKeyboardKey\b');
    final flutterWidgetsPattern = RegExp(
      r'''import\s+['"]package:flutter/(material|widgets|cupertino)\.dart['"]''',
    );

    final dirsToCheck = [
      Directory('lib/ui_v2/search'),
      Directory('lib/features/search'),
    ];

    test('no hex colour literals, Colors.*, or LogicalKeyboardKey in search folders', () {
      final violations = <String>[];
      for (final dir in dirsToCheck) {
        expect(dir.existsSync(), isTrue, reason: '${dir.path} must exist');
        for (final entity in dir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final lines = entity.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            final line = lines[i];
            if (hexPattern.hasMatch(line)) {
              violations.add('${entity.path}:${i + 1} hex literal');
            }
            if (colorsDotPattern.hasMatch(line)) {
              violations.add('${entity.path}:${i + 1} Colors.*');
            }
            if (logicalKeyPattern.hasMatch(line)) {
              violations.add('${entity.path}:${i + 1} LogicalKeyboardKey');
            }
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('lib/features/search/ contains no Flutter widget imports', () {
      final dir = Directory('lib/features/search');
      final violations = <String>[];
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final content = entity.readAsStringSync();
        if (flutterWidgetsPattern.hasMatch(content)) {
          violations.add(entity.path);
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  });
}

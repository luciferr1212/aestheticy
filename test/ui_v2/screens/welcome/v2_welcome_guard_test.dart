import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ui_v2 P6 Welcome static guards', () {
    final hexPattern = RegExp(r'\bColor\s*\(\s*0x|\bColor\.from');
    final nonTransparentColors =
        RegExp(r'\bColors\.(?!transparent\b)[a-zA-Z_][a-zA-Z0-9_]*');
    final logicalKeyPattern = RegExp(r'\bLogicalKeyboardKey\b');
    final flutterWidgetsPattern = RegExp(
      r'''import\s+['"]package:flutter/(material|widgets|cupertino)\.dart['"]''',
    );
    final dartIoPattern = RegExp(r'''import\s+['"]dart:io['"]''');

    final dirsToCheck = [
      Directory('lib/ui_v2/screens/welcome'),
      Directory('lib/features/welcome'),
    ];

    test('no hex colour literals, non-transparent Colors.*, LogicalKeyboardKey, dart:io, BackdropFilter, or >=1000 line files', () {
      final violations = <String>[];
      for (final dir in dirsToCheck) {
        expect(dir.existsSync(), isTrue, reason: '${dir.path} must exist');
        for (final entity in dir.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final path = entity.path.replaceAll('\\', '/');
          final src = entity.readAsStringSync();
          final lines = src.split('\n');

          if (lines.length >= 1000) {
            violations.add('$path exceeds 1000-line budget (${lines.length})');
          }
          if (hexPattern.hasMatch(src)) {
            violations.add('$path contains raw Color(...) / hex literal');
          }
          if (nonTransparentColors.hasMatch(src)) {
            violations.add('$path contains non-transparent Colors.*');
          }
          if (logicalKeyPattern.hasMatch(src)) {
            violations.add('$path references LogicalKeyboardKey');
          }
          if (dartIoPattern.hasMatch(src)) {
            violations.add('$path imports dart:io');
          }
          if (src.contains('BackdropFilter')) {
            violations.add('$path uses BackdropFilter (Welcome card must be matte)');
          }
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });

    test('lib/features/welcome/ contains no Flutter widget imports', () {
      final dir = Directory('lib/features/welcome');
      expect(dir.existsSync(), isTrue);
      final violations = <String>[];
      for (final entity in dir.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (flutterWidgetsPattern.hasMatch(entity.readAsStringSync())) {
          violations.add('$path imports Flutter widget library');
        }
      }
      expect(violations, isEmpty, reason: violations.join('\n'));
    });
  });
}

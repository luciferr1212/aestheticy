import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ui_v2 P7 Home static guards', () {
    const guardedFiles = [
      'lib/features/home/home_presentation_state.dart',
      'lib/features/home/home_presentation_controller.dart',
      'lib/ui_v2/screens/home/v2_home_hero_card.dart',
      'lib/ui_v2/screens/home/v2_home_section_row.dart',
      'lib/ui_v2/screens/home/v2_home_screen.dart',
      'lib/ui_v2/gallery/v2_home_gallery_preview.dart',
    ];

    const screenFiles = [
      'lib/ui_v2/screens/home/v2_home_hero_card.dart',
      'lib/ui_v2/screens/home/v2_home_section_row.dart',
      'lib/ui_v2/screens/home/v2_home_screen.dart',
    ];

    const featureFiles = [
      'lib/features/home/home_presentation_state.dart',
      'lib/features/home/home_presentation_controller.dart',
    ];

    test('no hex colour literals, non-transparent Colors.*, LogicalKeyboardKey, dart:io, BackdropFilter, theme branches, or >=1000 line files', () {
      final hexRe = RegExp(r'\bColor\s*\(\s*0x|\b0x[0-9a-fA-F]{6,8}\b');
      final colorsRe = RegExp(r'\bColors\.(?!transparent\b)\w+');
      final logicalKeyRe = RegExp(r'\bLogicalKeyboardKey\b');
      final dartIoRe = RegExp(r"import\s+'dart:io'");
      final backdropRe = RegExp(r'\bBackdropFilter\b');
      final themeBranchRe = RegExp(r'\bV2ThemeId\.|\.themeId\b');

      for (final path in guardedFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing file: $path');
        final content = file.readAsStringSync();
        final lines = file.readAsLinesSync();

        expect(lines.length, lessThan(1000), reason: '$path exceeds 1000 lines');
        expect(hexRe.hasMatch(content), isFalse, reason: 'Hex literal in $path');
        expect(
          colorsRe.hasMatch(content),
          isFalse,
          reason: 'Non-transparent Colors.* in $path',
        );
        expect(
          logicalKeyRe.hasMatch(content),
          isFalse,
          reason: 'LogicalKeyboardKey outside shortcut registry in $path',
        );
        expect(
          dartIoRe.hasMatch(content),
          isFalse,
          reason: 'dart:io import in $path',
        );
      }

      for (final path in screenFiles) {
        final content = File(path).readAsStringSync();
        expect(
          backdropRe.hasMatch(content),
          isFalse,
          reason: 'BackdropFilter not allowed in $path',
        );
        expect(
          themeBranchRe.hasMatch(content),
          isFalse,
          reason: 'Per-theme branch not allowed in $path',
        );
      }
    });

    test('lib/features/home/ contains no Flutter widget imports', () {
      final widgetImportRe = RegExp(
        r"import\s+'package:flutter/(material|cupertino|widgets)\.dart'",
      );
      for (final path in featureFiles) {
        final content = File(path).readAsStringSync();
        expect(
          widgetImportRe.hasMatch(content),
          isFalse,
          reason: 'Flutter widget import in $path',
        );
      }
    });
  });
}

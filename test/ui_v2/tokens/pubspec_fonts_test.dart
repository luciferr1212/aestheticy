import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every font file declared in pubspec.yaml exists on disk', () {
    final pubspec = File('pubspec.yaml');
    expect(pubspec.existsSync(), isTrue, reason: 'pubspec.yaml must exist');

    final lines = pubspec.readAsLinesSync();
    final families = <String>[];
    final declaredAssets = <String>[];

    var inFontsSection = false;
    final familyRe = RegExp(r'^\s*-\s*family:\s*(.+?)\s*$');
    final assetRe = RegExp(r'^\s*-\s*asset:\s*(.+?)\s*$');

    for (final line in lines) {
      final trimmed = line.trim();
      if (trimmed.isEmpty || trimmed.startsWith('#')) continue;

      if (!line.startsWith('  ')) {
        inFontsSection = false;
        continue;
      }
      if (RegExp(r'^  fonts:\s*$').hasMatch(line)) {
        inFontsSection = true;
        continue;
      }
      if (inFontsSection && RegExp(r'^  [a-zA-Z0-9_-]+:').hasMatch(line)) {
        inFontsSection = false;
        continue;
      }
      if (!inFontsSection) continue;

      final famMatch = familyRe.firstMatch(line);
      if (famMatch != null) {
        families.add(famMatch.group(1)!);
        continue;
      }
      final assetMatch = assetRe.firstMatch(line);
      if (assetMatch != null) {
        declaredAssets.add(assetMatch.group(1)!);
      }
    }

    expect(
      families,
      containsAll(['Roboto', 'Manrope', 'IBM Plex Sans Arabic', 'JetBrains Mono']),
    );
    expect(declaredAssets, isNotEmpty);

    final missing = <String>[];
    for (final assetPath in declaredAssets) {
      final file = File(assetPath);
      if (!file.existsSync() || file.lengthSync() == 0) {
        missing.add(assetPath);
      }
    }

    expect(
      missing,
      isEmpty,
      reason: 'Declared font assets missing or empty on disk: $missing',
    );
  });
}

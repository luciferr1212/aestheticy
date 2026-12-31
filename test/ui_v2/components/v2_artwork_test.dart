import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/library/cover_cache.dart';
import 'package:aestheticy/ui_v2/components/v2_artwork.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';
import 'package:aestheticy/ui_v2/tokens/v2_placeholder_palette.dart';

/// Minimal valid 1×1 PNG bytes for testing async file cover rendering.
final _kOneByOnePng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  Widget wrap(Widget child) {
    return MaterialApp(
      theme: buildV2Theme(),
      home: Scaffold(body: Center(child: child)),
    );
  }

  group('V2PlaceholderPalette deterministic hash & initials', () {
    test('hashes name deterministically into the 8 muted colours', () {
      final idx1 = V2PlaceholderPalette.indexForName('Lena Marwan');
      final idx2 = V2PlaceholderPalette.indexForName('Lena Marwan');
      expect(idx1, equals(idx2));
      expect(idx1, inInclusiveRange(0, 7));

      // Verify exact spec formula: h = (h * 31 + c) mod 2^32; index = h mod 8.
      var h = 0;
      const sample = 'Salt & Cedar';
      for (var i = 0; i < sample.length; i++) {
        h = (h * 31 + sample.codeUnitAt(i)) & 0xFFFFFFFF;
      }
      expect(V2PlaceholderPalette.indexForName(sample), equals(h % 8));
      expect(
        V2PlaceholderPalette.colorForName(sample),
        equals(V2PlaceholderPalette.tiles[h % 8]),
      );
    });

    test('extracts 1 or 2 initials cleanly for Latin, Arabic, and empty names', () {
      expect(V2PlaceholderPalette.extractInitials('Lena Marwan'), equals('LM'));
      expect(V2PlaceholderPalette.extractInitials('Dahab'), equals('D'));
      expect(V2PlaceholderPalette.extractInitials('لينا مروان'), equals('لم'));
      expect(V2PlaceholderPalette.extractInitials('   '), equals(''));
    });
  });

  group('V2Artwork widget', () {
    testWidgets('uses token radii for grid (12), row (6), bar (8), and ClipOval for round', (
      tester,
    ) async {
      await tester.pumpWidget(
        wrap(
          const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              V2Artwork(
                key: Key('art_grid'),
                name: 'Slow Tide',
                size: 150,
                radiusPreset: V2ArtworkRadius.grid,
              ),
              V2Artwork(
                key: Key('art_row'),
                name: 'Slow Tide',
                size: 40,
                radiusPreset: V2ArtworkRadius.row,
              ),
              V2Artwork(
                key: Key('art_bar'),
                name: 'Slow Tide',
                size: 52,
                radiusPreset: V2ArtworkRadius.bar,
              ),
              V2Artwork.round(
                key: Key('art_round'),
                name: 'Lena Marwan',
                size: 64,
              ),
            ],
          ),
        ),
      );

      ClipRRect readClip(Key key) => tester.widget<ClipRRect>(
            find.descendant(of: find.byKey(key), matching: find.byType(ClipRRect)),
          );

      expect(readClip(const Key('art_grid')).borderRadius, equals(BorderRadius.circular(V2Radius.coverGrid)));
      expect(readClip(const Key('art_row')).borderRadius, equals(BorderRadius.circular(V2Radius.xs)));
      expect(readClip(const Key('art_bar')).borderRadius, equals(BorderRadius.circular(V2Radius.control)));
      expect(
        find.descendant(of: find.byKey(const Key('art_round')), matching: find.byType(ClipOval)),
        findsOneWidget,
      );
      expect(find.text('LM'), findsOneWidget);
      expect(find.text('ST'), findsNWidgets(3));
    });

    testWidgets('loads cover from CoverCache asynchronously without synchronous decode in build', (
      tester,
    ) async {
      final tempDir = Directory.systemTemp.createTempSync('v2_artwork_test_');
      addTearDown(() {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      final coverKey = CoverCache.saveCoverSync(
        album: 'Slow Tide',
        artist: 'Lena Marwan',
        bytes: _kOneByOnePng,
        coversDirectory: tempDir.path,
      );

      await tester.pumpWidget(
        wrap(
          V2Artwork(
            name: 'Slow Tide',
            size: 80,
            coverKey: coverKey,
            coversDirectory: tempDir.path,
          ),
        ),
      );

      // Frame 1: Image.file is mounted (async off-thread decode), showing
      // placeholder via frameBuilder until async decode completes.
      expect(find.byType(Image), findsOneWidget);
      expect(find.text('ST'), findsOneWidget);

      // Missing cover key falls back cleanly to placeholder via errorBuilder.
      await tester.pumpWidget(
        wrap(
          V2Artwork(
            name: 'Missing Album',
            size: 80,
            coverKey: 'nonexistent_key_123',
            coversDirectory: tempDir.path,
          ),
        ),
      );
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('MA'), findsOneWidget);
    });

    test('source file has no raw Color literals and never calls sync file/image decode APIs', () {
      final src = File('lib/ui_v2/components/v2_artwork.dart').readAsStringSync();
      expect(RegExp(r'\bColor\s*\(').hasMatch(src), isFalse);
      expect(RegExp(r'\bColor\.from').hasMatch(src), isFalse);
      expect(src.contains('existsSync'), isFalse);
      expect(src.contains('lengthSync'), isFalse);
      expect(src.contains('readAsBytesSync'), isFalse);
      expect(src.contains('decodeImageFromList'), isFalse);
    });
  });
}

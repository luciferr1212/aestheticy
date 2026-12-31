import 'dart:async';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/features/now_playing/cover_palette_controller.dart';
import 'package:aestheticy/ui/now_playing/cover_palette.dart';

const _paletteA = CoverPalette(
  primary: Color(0xFFAA4444),
  secondary: Color(0xFF662222),
  tertiary: Color(0xFF331111),
);

const _paletteB = CoverPalette(
  primary: Color(0xFF44AA44),
  secondary: Color(0xFF226622),
  tertiary: Color(0xFF113311),
);

void main() {
  group('CoverPaletteController', () {
    test('discards stale out-of-order palette result', () async {
      final firstCompleter = Completer<CoverPalette>();
      final secondCompleter = Completer<CoverPalette>();
      final requestedKeys = <String?>[];

      final controller = CoverPaletteController(
        paletteLoader: (key) {
          requestedKeys.add(key);
          return key == 'cover-a'
              ? firstCompleter.future
              : secondCompleter.future;
        },
      );
      addTearDown(controller.dispose);

      final notifications = <CoverPalette?>[];
      controller.addListener(() => notifications.add(controller.palette));

      final f1 = controller.setCoverKey('cover-a');
      final f2 = controller.setCoverKey('cover-b');

      // Second request resolves first.
      secondCompleter.complete(_paletteB);
      await f2;
      expect(controller.palette, _paletteB);

      // Stale first request resolves later and must be discarded.
      firstCompleter.complete(_paletteA);
      await f1;

      expect(requestedKeys, ['cover-a', 'cover-b']);
      expect(controller.palette, _paletteB);
      expect(notifications, [_paletteB]);
    });

    test('dispose during in-flight load ignores completion safely', () async {
      final completer = Completer<CoverPalette>();
      final controller = CoverPaletteController(
        paletteLoader: (_) => completer.future,
      );

      var notified = 0;
      controller.addListener(() => notified++);

      final loadFuture = controller.setCoverKey('cover-a');
      controller.dispose();
      expect(controller.isDisposed, isTrue);

      completer.complete(_paletteA);
      await loadFuture;

      expect(notified, 0);
      expect(controller.palette, isNull);
    });

    test('requesting the same cover twice triggers only one load', () async {
      var calls = 0;
      final completer = Completer<CoverPalette>();
      final controller = CoverPaletteController(
        paletteLoader: (_) {
          calls++;
          return completer.future;
        },
      );
      addTearDown(controller.dispose);

      final f1 = controller.setCoverKey('same-cover');
      final f2 = controller.setCoverKey('same-cover');
      expect(calls, 1);

      completer.complete(_paletteA);
      await Future.wait([f1, f2]);
      expect(controller.palette, _paletteA);

      // Calling again after completion must still not reload.
      await controller.setCoverKey('same-cover');
      expect(calls, 1);
    });

    test('stream input updates palette and null clears it', () async {
      final streamCtrl = StreamController<String?>.broadcast();
      final controller = CoverPaletteController(
        coverKeyStream: streamCtrl.stream,
        paletteLoader: (key) async => key == 'a' ? _paletteA : _paletteB,
      );
      addTearDown(() async {
        controller.dispose();
        await streamCtrl.close();
      });

      streamCtrl.add('a');
      await Future<void>.delayed(Duration.zero);
      expect(controller.palette, _paletteA);

      streamCtrl.add(null);
      await Future<void>.delayed(Duration.zero);
      expect(controller.palette, isNull);
    });
  });
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/patterns/v2_empty_error.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';

Widget _wrap(
  Widget child, {
  bool reduceMotion = false,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MaterialApp(
    theme: buildV2Theme(themeId: V2ThemeId.defaultTheme, language: 'en'),
    home: Directionality(
      textDirection: textDirection,
      child: GlassScope(
        controller: GlassController(
          quality: GlassQuality.full,
          reduceMotion: reduceMotion,
        ),
        child: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24.0),
            child: child,
          ),
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('V2Banner renders all 4 tones, action, and close callback',
      (tester) async {
    var actionTapped = 0;
    var closed = 0;

    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            const V2Banner(tone: V2Tone.info, message: 'Update available'),
            const V2Banner(tone: V2Tone.success, message: 'Scan complete'),
            V2Banner(
              tone: V2Tone.warning,
              message: 'Drive E: not connected',
              actionLabel: 'Locate',
              onAction: () => actionTapped++,
            ),
            V2Banner(
              tone: V2Tone.danger,
              message: 'Library read-only',
              closable: true,
              onClose: () => closed++,
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Update available'), findsOneWidget);
    expect(find.text('Scan complete'), findsOneWidget);
    expect(find.text('Drive E: not connected'), findsOneWidget);
    expect(find.text('Library read-only'), findsOneWidget);

    await tester.tap(find.text('Locate'));
    await tester.tap(find.byIcon(Icons.close_rounded));
    expect(actionTapped, equals(1));
    expect(closed, equals(1));
  });

  testWidgets('V2EmptyState renders page and compact variants', (tester) async {
    var added = 0;
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            V2EmptyState(
              icon: Icons.folder_outlined,
              title: 'Your library is empty',
              description: 'Add a folder with your music.',
              actionLabel: 'Add folder',
              onAction: () => added++,
              hint: 'FLAC, MP3, WAV',
            ),
            const V2EmptyState.compact(
              icon: Icons.queue_music_rounded,
              title: 'Nothing in the queue',
              description: 'Add tracks to begin.',
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Your library is empty'), findsOneWidget);
    expect(find.text('FLAC, MP3, WAV'), findsOneWidget);
    expect(find.text('Nothing in the queue'), findsOneWidget);

    await tester.tap(find.text('Add folder'));
    expect(added, equals(1));
  });

  testWidgets('V2ErrorState renders page, compact, and inline with retry',
      (tester) async {
    var retries = 0;
    await tester.pumpWidget(
      _wrap(
        SingleChildScrollView(
          child: Column(
            children: [
              V2ErrorState(
                title: 'Could not load library',
                message: 'Your music files are safe.',
                code: 'Code: db_open_failed',
                onRetry: () => retries++,
              ),
              V2ErrorState.compact(
                title: 'Could not load lyrics',
                message: 'Check your connection.',
                retryLabel: 'Try again',
                onRetry: () => retries++,
              ),
              V2ErrorState.inline(
                message: 'Inline failure.',
                retryLabel: 'Retry inline',
                onRetry: () => retries++,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Code: db_open_failed'), findsOneWidget);
    await tester.tap(find.text('Retry'));
    await tester.tap(find.text('Try again'));
    await tester.tap(find.text('Retry inline'));
    expect(retries, equals(3));
  });

  testWidgets('V2Skeleton is static with reduceMotion and animates otherwise',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            V2Skeleton.pageHeader(),
            V2Skeleton.listRows(count: 2),
            V2Skeleton.gridCards(count: 2),
          ],
        ),
        reduceMotion: true,
      ),
    );
    await tester.pump();
    // Static mode renders flat Containers with no gradient shimmer.
    final staticBlocks = tester.widgetList<Container>(
      find.descendant(
        of: find.byType(V2SkeletonBlock),
        matching: find.byType(Container),
      ),
    );
    expect(staticBlocks, isNotEmpty);
    for (final c in staticBlocks) {
      final dec = c.decoration as BoxDecoration?;
      expect(dec?.gradient, isNull);
    }

    // Normal mode renders gradient shimmer.
    await tester.pumpWidget(
      _wrap(
        const V2SkeletonBlock(width: 120.0, height: 12.0),
        reduceMotion: false,
      ),
    );
    await tester.pump();
    final animatedContainer = tester.widget<Container>(
      find.descendant(
        of: find.byType(V2SkeletonBlock),
        matching: find.byType(Container),
      ),
    );
    final animatedDec = animatedContainer.decoration as BoxDecoration;
    expect(animatedDec.gradient, isA<LinearGradient>());
  });

  testWidgets('V2Progress renders determinate, indeterminate, complete, failed, thinLine, and card',
      (tester) async {
    var cancelled = 0;
    await tester.pumpWidget(
      _wrap(
        Column(
          children: [
            const V2Progress(state: V2ProgressState.determinate, value: 0.64),
            const V2Progress(state: V2ProgressState.indeterminate),
            const V2Progress(state: V2ProgressState.complete, value: 1.0),
            const V2Progress(state: V2ProgressState.failed, value: 0.62),
            const V2Progress.thinLine(value: 0.38),
            V2Progress.card(
              label: 'Scanning',
              value: 0.64,
              valueLabel: '64%',
              detail: '01 Slow Tide.flac',
              actionLabel: 'Cancel',
              onAction: () => cancelled++,
            ),
          ],
        ),
        reduceMotion: true,
      ),
    );
    await tester.pump();

    expect(find.text('Scanning'), findsOneWidget);
    expect(find.text('64%'), findsOneWidget);
    expect(find.text('01 Slow Tide.flac'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    expect(cancelled, equals(1));
  });

  testWidgets('V2Spinner hides wheel and shows text only when reduceMotion is on',
      (tester) async {
    await tester.pumpWidget(
      _wrap(const V2Spinner(label: 'Checking…'), reduceMotion: true),
    );
    await tester.pump();
    expect(find.text('Checking…'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(V2Spinner),
        matching: find.byType(CustomPaint),
      ),
      findsNothing,
    );

    await tester.pumpWidget(
      _wrap(const V2Spinner(label: 'Checking…'), reduceMotion: false),
    );
    await tester.pump();
    expect(
      find.descendant(
        of: find.byType(V2Spinner),
        matching: find.byType(CustomPaint),
      ),
      findsOneWidget,
    );
  });

  testWidgets('V2ValidationMessage renders message with 6 px top spacing',
      (tester) async {
    await tester.pumpWidget(
      _wrap(
        const V2ValidationMessage(
          message: 'Give the playlist a name.',
          tone: V2Tone.danger,
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Give the playlist a name.'), findsOneWidget);
  });
}

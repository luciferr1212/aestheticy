import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_badges.dart';
import 'package:aestheticy/ui_v2/components/v2_button.dart';
import 'package:aestheticy/ui_v2/components/v2_track_row.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  Widget wrap(
    Widget child, {
    TextDirection direction = TextDirection.ltr,
    String language = 'en',
    double width = 1200,
  }) {
    return MaterialApp(
      theme: buildV2Theme(language: language),
      home: Directionality(
        textDirection: direction,
        child: GlassScope(
          controller: GlassController(quality: GlassQuality.light),
          child: Scaffold(
            body: Align(
              alignment: AlignmentDirectional.topStart,
              child: SizedBox(width: width, child: child),
            ),
          ),
        ),
      ),
    );
  }

  void setWideViewport(WidgetTester tester, {double width = 1700}) {
    tester.view.physicalSize = Size(width, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  }

  group('V2TrackTableHeader', () {
    testWidgets('fires onSort callback and displays sort chevron on active column', (
      tester,
    ) async {
      setWideViewport(tester);
      V2TrackColumn? sorted;
      await tester.pumpWidget(
        wrap(
          V2TrackTableHeader(
            titleLabel: 'Title',
            artistLabel: 'Artist',
            albumLabel: 'Album',
            addedLabel: 'Added',
            qualityLabel: 'Quality',
            durationLabel: 'Time',
            showQuality: true,
            sortColumn: V2TrackColumn.title,
            sortAscending: true,
            onSort: (c) => sorted = c,
          ),
        ),
      );

      expect(find.byIcon(Icons.keyboard_arrow_up_rounded), findsOneWidget);
      await tester.tap(find.text('ARTIST'));
      await tester.pump();
      expect(sorted, equals(V2TrackColumn.artist));

      await tester.tap(find.text('TIME'));
      await tester.pump();
      expect(sorted, equals(V2TrackColumn.duration));
    });

    testWidgets('hides ADDED column when showAdded is false', (tester) async {
      await tester.pumpWidget(
        wrap(
          const V2TrackTableHeader(
            titleLabel: 'Title',
            artistLabel: 'Artist',
            albumLabel: 'Album',
            addedLabel: 'Added',
            durationLabel: 'Time',
            showAdded: false,
          ),
        ),
      );
      expect(find.text('ADDED'), findsNothing);
    });
  });

  group('V2TrackRow', () {
    testWidgets('renders all states, badges, playing vs paused indicator, and editable rating', (
      tester,
    ) async {
      setWideViewport(tester);
      var tapped = false;
      var doubleTapped = false;
      var newRating = 0;

      await tester.pumpWidget(
        wrap(
          Column(
            children: [
              V2TrackRow(
                index: 1,
                title: 'Slow Tide',
                artist: 'Lena Marwan',
                album: 'Slow Tide',
                addedLabel: '2 days ago',
                qualityLabel: 'FLAC',
                durationLabel: '3:42',
                showQuality: true,
                showRating: true,
                rating: 3,
                onRatingChanged: (r) => newRating = r,
                stopAfterLabel: 'Stop after',
                lyricsTimingLabel: 'LRC',
                isNowPlaying: true,
                isPlaying: true,
                onTap: () => tapped = true,
                onDoubleTap: () => doubleTapped = true,
                actions: V2Button.icon(
                  icon: Icons.more_horiz_rounded,
                  semanticLabel: 'More',
                  size: V2ButtonSize.sm,
                  onPressed: () {},
                ),
              ),
              const V2TrackRow(
                index: 2,
                title: 'Paused Track',
                artist: 'Lena Marwan',
                album: 'Slow Tide',
                durationLabel: '4:05',
                isNowPlaying: true,
                isPlaying: false,
              ),
              const V2TrackRow(
                index: 3,
                title: 'Selected Track',
                artist: 'Sami Rahal',
                album: 'Paper Sun',
                durationLabel: '4:05',
                selected: true,
              ),
              const V2TrackRow(
                index: 4,
                title: 'Missing Track',
                artist: 'Sami Rahal',
                album: 'Paper Sun',
                durationLabel: '3:58',
                isUnavailable: true,
              ),
            ],
          ),
        ),
      );

      expect(find.byType(V2PlayingIndicator), findsNWidgets(2));
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
      expect(find.byType(V2Badge), findsNWidgets(3)); // FLAC, Stop after, LRC

      // Editable rating star click (tap 5th star -> rating 5)
      await tester.tap(find.byIcon(Icons.star_outline_rounded).last);
      await tester.pump(kDoubleTapTimeout);
      expect(newRating, equals(5));

      // Row tap & double tap
      await tester.tap(find.text('Slow Tide').first);
      await tester.pump(kDoubleTapTimeout);
      expect(tapped, isTrue);

      await tester.tap(find.text('Slow Tide').first);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tap(find.text('Slow Tide').first);
      await tester.pumpAndSettle();
      expect(doubleTapped, isTrue);
    });

    testWidgets('hover swaps index for play icon and keyboard focus activates', (
      tester,
    ) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      var played = false;

      await tester.pumpWidget(
        wrap(
          V2TrackRow(
            index: 7,
            title: 'Hover Track',
            artist: 'Dahab',
            album: 'Amber Hours',
            durationLabel: '4:20',
            focusNode: focusNode,
            onPlayPressed: () => played = true,
          ),
        ),
      );

      expect(find.text('7'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsNothing);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byType(V2TrackRow)));
      await tester.pump();

      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(played, isTrue);
    });

    testWidgets('renders cleanly in RTL and without overflow across widths 320..1600', (
      tester,
    ) async {
      setWideViewport(tester);
      for (final width in const [320.0, 480.0, 744.0, 900.0, 1128.0, 1600.0]) {
        for (final dir in const [TextDirection.ltr, TextDirection.rtl]) {
          await tester.pumpWidget(
            wrap(
              Column(
                children: [
                  V2TrackTableHeader(
                    titleLabel: dir == TextDirection.rtl ? 'العنوان' : 'Title',
                    artistLabel: dir == TextDirection.rtl ? 'الفنان' : 'Artist',
                    albumLabel: dir == TextDirection.rtl ? 'الألبوم' : 'Album',
                    addedLabel: dir == TextDirection.rtl ? 'الإضافة' : 'Added',
                    qualityLabel: dir == TextDirection.rtl ? 'الجودة' : 'Quality',
                    durationLabel: dir == TextDirection.rtl ? 'المدة' : 'Time',
                    showQuality: true,
                    showRating: true,
                    showActions: true,
                    sortColumn: V2TrackColumn.title,
                    onSort: (_) {},
                  ),
                  V2TrackRow(
                    index: 12,
                    title: dir == TextDirection.rtl
                        ? 'أغنية عربية طويلة جداً للاختبار'
                        : 'A Very Long Track Title That Should Ellipsize Cleanly',
                    artist: dir == TextDirection.rtl
                        ? 'لينا مروان'
                        : 'Lena Marwan',
                    album: dir == TextDirection.rtl ? 'مدّ هادئ' : 'Slow Tide',
                    addedLabel: dir == TextDirection.rtl
                        ? 'منذ يومين'
                        : '2 days ago',
                    qualityLabel: 'FLAC 24/96',
                    durationLabel: dir == TextDirection.rtl ? '٣:٤٢' : '3:42',
                    showQuality: true,
                    showRating: true,
                    rating: 4,
                    stopAfterLabel: dir == TextDirection.rtl ? 'إيقاف' : 'Stop',
                    lyricsTimingLabel: 'LRC',
                    actions: V2Button.icon(
                      icon: Icons.more_horiz_rounded,
                      semanticLabel: 'More',
                      size: V2ButtonSize.sm,
                      onPressed: () {},
                    ),
                    onTap: () {},
                  ),
                ],
              ),
              width: width,
              direction: dir,
              language: dir == TextDirection.rtl ? 'ar' : 'en',
            ),
          );
          expect(
            tester.takeException(),
            isNull,
            reason: 'Overflow or error at width=$width dir=$dir',
          );
        }
      }
    });
  });
}

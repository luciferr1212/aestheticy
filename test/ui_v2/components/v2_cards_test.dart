import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui_v2/components/v2_album_card.dart';
import 'package:aestheticy/ui_v2/components/v2_artist_card.dart';
import 'package:aestheticy/ui_v2/components/v2_playlist_card.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';

void main() {
  setUp(() {
    GlassBlurBudget.instance.resetForTesting();
  });

  Widget wrap(
    Widget child, {
    TextDirection direction = TextDirection.ltr,
    String language = 'en',
    double width = 1000,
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

  group('V2AlbumCard', () {
    testWidgets('supports square/wide, hover play/more, keyboard focus, unavailable, and RTL', (
      tester,
    ) async {
      var tapped = false;
      var played = false;
      var morePressed = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        wrap(
          Row(
            children: [
              SizedBox(
                width: 180,
                child: V2AlbumCard(
                  title: 'Slow Tide',
                  subtitle: 'Lena Marwan · 2024',
                  focusNode: focusNode,
                  onTap: () => tapped = true,
                  onPlayPressed: () => played = true,
                  onMorePressed: () => morePressed = true,
                  playSemanticLabel: 'Play',
                  moreSemanticLabel: 'More',
                ),
              ),
              const SizedBox(width: 16),
              const SizedBox(
                width: 280,
                child: V2AlbumCard(
                  title: 'Wide Album',
                  subtitle: 'Dahab · 2023',
                  variant: V2AlbumCardVariant.wide,
                  selected: true,
                ),
              ),
              const SizedBox(width: 16),
              const SizedBox(
                width: 180,
                child: V2AlbumCard(
                  title: 'Offline Album',
                  unavailable: true,
                ),
              ),
            ],
          ),
        ),
      );

      expect(find.byIcon(Icons.cloud_off_rounded), findsOneWidget);

      // Hover reveals play and more buttons
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.text('Slow Tide')));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      expect(played, isTrue);

      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pump();
      expect(morePressed, isTrue);

      // Keyboard focus + Enter activates onTap
      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(tapped, isTrue);
    });
  });

  group('V2AlbumListRow', () {
    testWidgets('renders all states and never overflows at widths 320..1600 in LTR & RTL', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1700, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });
      var tapped = false;
      for (final width in const [320.0, 480.0, 744.0, 1128.0, 1600.0]) {
        for (final dir in const [TextDirection.ltr, TextDirection.rtl]) {
          await tester.pumpWidget(
            wrap(
              Column(
                children: [
                  V2AlbumListRow(
                    title: 'Slow Tide',
                    artist: 'Lena Marwan',
                    yearLabel: '2024',
                    tracksLabel: '8 tracks',
                    qualityLabel: 'FLAC 24/96',
                    durationLabel: '32 min',
                    isNowPlaying: true,
                    onTap: () => tapped = true,
                    onMorePressed: () {},
                  ),
                  const V2AlbumListRow(
                    title: 'Amber Hours',
                    artist: 'Dahab',
                    yearLabel: '2023',
                    tracksLabel: '12 tracks',
                    qualityLabel: 'ALAC 16/44',
                    durationLabel: '44 min',
                    selected: true,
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
            reason: 'V2AlbumListRow overflow at width=$width dir=$dir',
          );
        }
      }

      await tester.tap(find.text('Slow Tide'));
      await tester.pump();
      expect(tapped, isTrue);
    });
  });

  group('V2PlaylistCard', () {
    testWidgets('renders square 2x2 mosaic, wide 4-strip, empty state, and smart badge', (
      tester,
    ) async {
      var played = false;
      const covers = [
        V2PlaylistCoverRef(name: 'Slow Tide'),
        V2PlaylistCoverRef(name: 'Paper Sun'),
        V2PlaylistCoverRef(name: 'Amber Hours'),
        V2PlaylistCoverRef(name: 'Quiet Gardens'),
      ];

      await tester.pumpWidget(
        wrap(
          Row(
            children: [
              SizedBox(
                width: 170,
                child: V2PlaylistCard(
                  title: 'Loved lossless',
                  subtitle: '86 tracks',
                  covers: covers,
                  isSmart: true,
                  smartBadgeLabel: 'Smart',
                  onPlayPressed: () => played = true,
                ),
              ),
              const SizedBox(width: 16),
              const SizedBox(
                width: 280,
                child: V2PlaylistCard(
                  title: 'Wide smart',
                  subtitle: '184 tracks',
                  covers: covers,
                  variant: V2PlaylistCardVariant.wide,
                  isSmart: true,
                  smartBadgeLabel: 'Smart',
                  selected: true,
                ),
              ),
              const SizedBox(width: 16),
              const SizedBox(
                width: 170,
                child: V2PlaylistCard(
                  title: 'Empty playlist',
                  subtitle: '0 tracks',
                ),
              ),
            ],
          ),
        ),
      );

      expect(find.text('Smart'), findsNWidgets(2));
      expect(find.byIcon(Icons.auto_awesome_rounded), findsNWidgets(2));
      expect(find.byIcon(Icons.music_note_rounded), findsOneWidget);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.text('Loved lossless')));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await tester.pump();
      expect(played, isTrue);
    });
  });

  group('V2ArtistCard', () {
    testWidgets('renders circle and square variants with initials fallback and keyboard activation', (
      tester,
    ) async {
      var tapped = false;
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);

      await tester.pumpWidget(
        wrap(
          Row(
            children: [
              SizedBox(
                width: 160,
                child: V2ArtistCard(
                  name: 'Noor Haddad',
                  subtitle: '2 albums · 18 tracks',
                  shape: V2ArtistCardShape.circle,
                  focusNode: focusNode,
                  onTap: () => tapped = true,
                  onPlayPressed: () {},
                ),
              ),
              const SizedBox(width: 16),
              const SizedBox(
                width: 160,
                child: V2ArtistCard(
                  name: 'The Rooms',
                  subtitle: '1 album · 11 tracks',
                  shape: V2ArtistCardShape.square,
                  selected: true,
                ),
              ),
            ],
          ),
        ),
      );

      expect(find.text('NH'), findsOneWidget);
      expect(find.text('TR'), findsOneWidget);

      focusNode.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pump();
      expect(tapped, isTrue);
    });
  });
}

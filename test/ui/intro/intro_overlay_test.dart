import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/ui/intro/intro_overlay.dart';
import 'package:aestheticy/ui/intro/intro_pen_painter.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/theme/app_theme.dart';

const Key _overlayKey = Key('intro_overlay');
const Key _underneathKey = Key('app_underneath');

class _IntroHost extends StatefulWidget {
  const _IntroHost({
    required this.userName,
    required this.reduceMotion,
    required this.finished,
  });

  final String userName;
  final bool reduceMotion;
  final ValueNotifier<int> finished;

  @override
  State<_IntroHost> createState() => _IntroHostState();
}

class _IntroHostState extends State<_IntroHost> {
  bool _show = true;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(key: _underneathKey, color: Color(0xFF223344)),
        if (_show)
          IntroOverlay(
            key: _overlayKey,
            userName: widget.userName,
            reduceMotion: widget.reduceMotion,
            onFinished: () {
              widget.finished.value++;
              setState(() => _show = false);
            },
          ),
      ],
    );
  }
}

Future<ValueNotifier<int>> _pumpIntro(
  WidgetTester tester, {
  String language = 'en',
  String userName = '',
  bool reduceMotion = false,
  Size size = const Size(1280, 800),
  VoidCallback? onSpace,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final store = SettingsStore(initialSettings: AppSettings(language: language));
  addTearDown(store.dispose);
  final finished = ValueNotifier<int>(0);
  addTearDown(finished.dispose);
  await tester.pumpWidget(
    SettingsScope(
      store: store,
      child: MaterialApp(
        theme: buildAppTheme(),
        locale: Locale(language),
        builder: (context, child) => Directionality(
          textDirection:
              language == 'ar' ? TextDirection.rtl : TextDirection.ltr,
          child: child!,
        ),
        home: Scaffold(
          body: CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              const SingleActivator(LogicalKeyboardKey.space):
                  onSpace ?? () {},
            },
            child: Focus(
              autofocus: true,
              child: _IntroHost(
                userName: userName,
                reduceMotion: reduceMotion,
                finished: finished,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  return finished;
}

IntroPenTextPainter _painter(WidgetTester tester, String which) {
  final paint = tester.widget<CustomPaint>(find.byKey(Key('intro_pen_$which')));
  return paint.painter! as IntroPenTextPainter;
}

double _outerOpacity(WidgetTester tester) {
  final opacity = find
      .descendant(of: find.byKey(_overlayKey), matching: find.byType(Opacity))
      .first;
  return tester.widget<Opacity>(opacity).opacity;
}

Future<void> _pumpToEnd(WidgetTester tester, {int millis = 4200}) async {
  await tester.pump(Duration(milliseconds: millis));
  await tester.pump();
}

void main() {
  const timeout = Timeout(Duration(seconds: 30));

  group('IntroOverlay lifecycle', () {
    testWidgets(
      'is present at start, the app is built behind it, and it removes itself with no pending tickers',
      timeout: timeout,
      (tester) async {
        final finished = await _pumpIntro(tester, userName: 'Mido');
        expect(find.byKey(_overlayKey), findsOneWidget);
        expect(find.byKey(_underneathKey), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 1500));
        expect(find.byKey(_overlayKey), findsOneWidget);
        expect(finished.value, 0);

        await _pumpToEnd(tester, millis: 2400);
        expect(find.byKey(_overlayKey), findsNothing);
        expect(find.byKey(_underneathKey), findsOneWidget);
        expect(finished.value, 1);
        expect(tester.binding.transientCallbackCount, 0);
        expect(tester.binding.hasScheduledFrame, isFalse);
      },
    );

    testWidgets(
      'never uses blur: no BackdropFilter or ImageFiltered in the overlay',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(tester, userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 1200));
        final overlay = find.byKey(_overlayKey);
        expect(
          find.descendant(of: overlay, matching: find.byType(BackdropFilter)),
          findsNothing,
        );
        expect(
          find.descendant(of: overlay, matching: find.byType(ImageFiltered)),
          findsNothing,
        );
        await _pumpToEnd(tester);
      },
    );

    testWidgets(
      'a click skips with a 200 ms fade and removes the overlay',
      timeout: timeout,
      (tester) async {
        final finished = await _pumpIntro(tester, userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 600));
        expect(_outerOpacity(tester), 1.0);

        await tester.tap(find.byKey(const Key('intro_tap_target')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(_overlayKey), findsOneWidget);
        expect(_outerOpacity(tester), closeTo(0.5, 0.06));

        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(find.byKey(_overlayKey), findsNothing);
        expect(finished.value, 1);
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    testWidgets(
      'Escape skips the intro',
      timeout: timeout,
      (tester) async {
        final finished = await _pumpIntro(tester, userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(_overlayKey), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(find.byKey(_overlayKey), findsNothing);
        expect(finished.value, 1);
      },
    );

    testWidgets(
      'Enter skips the intro',
      timeout: timeout,
      (tester) async {
        final finished = await _pumpIntro(tester, userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.byKey(_overlayKey), findsOneWidget);
        await tester.pump(const Duration(milliseconds: 150));
        await tester.pump();
        expect(find.byKey(_overlayKey), findsNothing);
        expect(finished.value, 1);
      },
    );

    testWidgets(
      'Space is not consumed and does not skip',
      timeout: timeout,
      (tester) async {
        var spaceCount = 0;
        await _pumpIntro(
          tester,
          userName: 'Mido',
          onSpace: () => spaceCount++,
        );
        await tester.pump(const Duration(milliseconds: 400));
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pump(const Duration(milliseconds: 300));
        expect(spaceCount, 1);
        expect(find.byKey(_overlayKey), findsOneWidget);
        expect(_outerOpacity(tester), 1.0);
        await _pumpToEnd(tester);
      },
    );

    testWidgets(
      'media keys are not consumed',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(tester, userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 400));
        await tester.sendKeyEvent(LogicalKeyboardKey.mediaPlayPause);
        await tester.sendKeyEvent(LogicalKeyboardKey.mediaTrackNext);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(_overlayKey), findsOneWidget);
        expect(_outerOpacity(tester), 1.0);
        await _pumpToEnd(tester);
      },
    );
  });

  group('IntroOverlay texts', () {
    testWidgets(
      'empty or blank name shows the credit "by mido"; hero is Aestheticy',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(tester, userName: '');
        await tester.pump(const Duration(milliseconds: 200));
        expect(_painter(tester, 'user').text, 'by mido');
        expect(_painter(tester, 'hero').text, 'Aestheticy');
        expect(_painter(tester, 'welcome').text, 'Welcome to');
        await _pumpToEnd(tester);

        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpIntro(tester, userName: '   ');
        await tester.pump(const Duration(milliseconds: 200));
        expect(_painter(tester, 'user').text, 'by mido');
        await _pumpToEnd(tester);
      },
    );

    testWidgets(
      'saved name is trimmed and limited to 24 characters',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(tester, userName: '  Mido  ');
        await tester.pump(const Duration(milliseconds: 200));
        expect(_painter(tester, 'user').text, 'Mido');
        await _pumpToEnd(tester);

        await tester.pumpWidget(const SizedBox.shrink());
        await _pumpIntro(tester, userName: 'a' * 60);
        await tester.pump(const Duration(milliseconds: 200));
        expect(_painter(tester, 'user').text, 'a' * 24);
        await _pumpToEnd(tester);
      },
    );

    testWidgets(
      'stroke widths follow the font scale (0.8 hero, 0.65 others)',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(tester, userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 200));
        final hero = _painter(tester, 'hero');
        final welcome = _painter(tester, 'welcome');
        final user = _painter(tester, 'user');
        final heroScale = hero.strokeWidth / 0.8;
        expect(welcome.strokeWidth, closeTo(heroScale * 0.39 * 0.65, 1e-6));
        expect(user.strokeWidth, closeTo(heroScale * 0.51 * 0.65, 1e-6));
        await _pumpToEnd(tester);
      },
    );

    testWidgets(
      'Arabic UI mirrors the composition and reveals Arabic text with the fallback wipe',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(tester, language: 'ar', userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 800));

        // Arabic welcome is not pen-drawable: normal font + soft wipe.
        expect(find.text('أهلاً بك في'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(_overlayKey),
            matching: find.byType(ShaderMask),
          ),
          findsWidgets,
        );
        // Hero stays Latin and LTR (pen written).
        expect(_painter(tester, 'hero').text, 'Aestheticy');

        // Mirrored: welcome sits on the right, the name on the left.
        final welcomeX =
            tester.getCenter(find.byKey(const Key('intro_text_welcome'))).dx;
        final userX =
            tester.getCenter(find.byKey(const Key('intro_text_user'))).dx;
        expect(welcomeX, greaterThan(userX));

        await tester.pump(const Duration(milliseconds: 800));
        // After its window the wipe is gone and the text is fully visible.
        expect(
          find.descendant(
            of: find.byKey(const Key('intro_text_welcome')),
            matching: find.byType(ShaderMask),
          ),
          findsNothing,
        );
        expect(find.text('أهلاً بك في'), findsOneWidget);
        await _pumpToEnd(tester);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'LTR UI places Welcome on the left and the name on the right',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(tester, userName: 'Mido');
        await tester.pump(const Duration(milliseconds: 200));
        final welcomeX =
            tester.getCenter(find.byKey(const Key('intro_text_welcome'))).dx;
        final userX =
            tester.getCenter(find.byKey(const Key('intro_text_user'))).dx;
        expect(welcomeX, lessThan(userX));
        await _pumpToEnd(tester);
      },
    );

    testWidgets(
      'weird and very long names never crash and never overflow',
      timeout: timeout,
      (tester) async {
        final names = <String>[
          '😀🎵🎶',
          'e\u0301' * 30,
          'Z\u0335\u0328a\u0338l\u0335g\u0336o\u0337',
          'محمد علي',
          'Mido محمد',
          'W' * 100,
          'line\nbreak\tname',
          'Ünïcödé Ñame',
          '日本語の名前',
          'a\u200Bb',
          '\u202Eevil',
        ];
        for (final language in const ['en', 'ar']) {
          for (final name in names) {
            await _pumpIntro(tester, language: language, userName: name);
            await tester.pump(const Duration(milliseconds: 700));
            await tester.pump(const Duration(milliseconds: 1500));
            await tester.pump(const Duration(milliseconds: 800));
            expect(
              tester.takeException(),
              isNull,
              reason: 'name "$name" ($language)',
            );
            await _pumpToEnd(tester, millis: 1500);
            expect(find.byKey(_overlayKey), findsNothing);
            await tester.pumpWidget(const SizedBox.shrink());
          }
        }
      },
    );

    for (final size in const [Size(800, 600), Size(3840, 2160)]) {
      for (final language in const ['en', 'ar']) {
        testWidgets(
          'all texts stay inside a ${size.width.toInt()}x${size.height.toInt()} window ($language)',
          timeout: timeout,
          (tester) async {
            await _pumpIntro(
              tester,
              language: language,
              userName: 'W' * 40,
              size: size,
            );
            await tester.pump(const Duration(milliseconds: 300));
            final window = Offset.zero & size;
            for (final which in const ['welcome', 'hero', 'user']) {
              final rect =
                  tester.getRect(find.byKey(Key('intro_text_$which')));
              expect(rect.left, greaterThanOrEqualTo(window.left - 0.01));
              expect(rect.top, greaterThanOrEqualTo(window.top - 0.01));
              expect(rect.right, lessThanOrEqualTo(window.right + 0.01));
              expect(rect.bottom, lessThanOrEqualTo(window.bottom + 0.01));
            }
            await _pumpToEnd(tester);
          },
        );
      }
    }
  });

  group('IntroOverlay reduce motion', () {
    testWidgets(
      'fades the three texts in together and finishes after 1.6 s',
      timeout: timeout,
      (tester) async {
        final finished = await _pumpIntro(
          tester,
          userName: 'Mido',
          reduceMotion: true,
        );
        await tester.pump(const Duration(milliseconds: 200));
        for (final which in const ['welcome', 'hero', 'user']) {
          expect(find.byKey(Key('intro_pen_$which')), findsOneWidget);
          expect(_painter(tester, which).timeline.reduceMotion, isTrue);
        }
        await tester.pump(const Duration(milliseconds: 800));
        expect(find.byKey(_overlayKey), findsOneWidget);
        expect(_outerOpacity(tester), 1.0);

        await _pumpToEnd(tester, millis: 700);
        expect(find.byKey(_overlayKey), findsNothing);
        expect(finished.value, 1);
        expect(tester.binding.transientCallbackCount, 0);
      },
    );

    testWidgets(
      'Arabic reduce motion uses a plain fade, no wipe',
      timeout: timeout,
      (tester) async {
        await _pumpIntro(
          tester,
          language: 'ar',
          userName: 'محمد',
          reduceMotion: true,
        );
        await tester.pump(const Duration(milliseconds: 200));
        expect(find.text('أهلاً بك في'), findsOneWidget);
        expect(find.text('محمد'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(_overlayKey),
            matching: find.byType(ShaderMask),
          ),
          findsNothing,
        );
        await _pumpToEnd(tester, millis: 1700);
        expect(find.byKey(_overlayKey), findsNothing);
      },
    );
  });
}

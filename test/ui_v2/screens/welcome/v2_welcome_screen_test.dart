import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/features/welcome/welcome_controller.dart';
import 'package:aestheticy/features/welcome/welcome_state.dart';
import 'package:aestheticy/library/library_scanner.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/scan_service.dart';
import 'package:aestheticy/ui/glass/glass_blur_budget.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/glass/glass_scope.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui_v2/gallery/v2_shell_gallery.dart';
import 'package:aestheticy/ui_v2/screens/welcome/v2_welcome_screen.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_builder.dart';
import 'package:aestheticy/ui_v2/theme/v2_theme_id.dart';
import 'package:aestheticy/ui_v2/tokens/generated/v2_tokens.g.dart';
import '../../../library/fake_library_repository.dart';

class _ControlledWidgetWelcomeScanService extends ScanService {
  bool _fakeScanning = false;
  ScanProgress _fakeProgress = const ScanProgress();
  int _fakeVersion = 0;
  int addCalls = 0;
  int rescanCalls = 0;
  int cancelCalls = 0;
  AppError? nextAddError;

  _ControlledWidgetWelcomeScanService({required super.repository});

  @override
  bool get isScanning => _fakeScanning;

  @override
  ScanProgress get currentProgress => _fakeProgress;

  @override
  int get libraryVersion => _fakeVersion;

  void simulateScanning({
    required bool scanning,
    ScanProgress progress = const ScanProgress(),
  }) {
    _fakeScanning = scanning;
    _fakeProgress = progress;
    notifyListeners();
  }

  @override
  Future<Result<LibraryFolder>> addFolderResult(String path) async {
    addCalls++;
    if (nextAddError != null) {
      return Err(nextAddError!);
    }
    final folder = await repository.addFolder(path);
    _fakeVersion++;
    notifyListeners();
    return Ok(folder);
  }

  @override
  Future<void> rescanAll({bool forceReindex = false}) async {
    rescanCalls++;
    _fakeVersion++;
    notifyListeners();
  }

  @override
  void cancel() {
    cancelCalls++;
    _fakeScanning = false;
    _fakeProgress = _fakeProgress.copyWith(done: true);
    notifyListeners();
  }
}

Widget _wrapWelcome({
  required Widget child,
  required SettingsStore settingsStore,
  V2ThemeId themeId = V2ThemeId.defaultTheme,
  String language = 'en',
}) {
  final isAr = language == 'ar';
  final theme = buildV2Theme(
    themeId: themeId,
    language: language,
    hue: themeId.isDynamic ? V2DynamicThemeTokens.songSampleTealHue : null,
  );
  return SettingsScope(
    store: settingsStore,
    child: MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: theme,
      home: Directionality(
        textDirection: isAr ? TextDirection.rtl : TextDirection.ltr,
        child: GlassScope(
          controller: GlassController(
            quality: GlassQuality.full,
            reduceMotion: true,
          ),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
}

void main() {
  group('V2WelcomeScreen widget tests', () {
    late FakeLibraryRepository repo;
    late _ControlledWidgetWelcomeScanService scanService;
    late SettingsStore settingsStore;

    setUp(() {
      GlassBlurBudget.instance.resetForTesting();
      repo = FakeLibraryRepository();
      scanService = _ControlledWidgetWelcomeScanService(repository: repo);
      settingsStore = SettingsStore(
        initialSettings: const AppSettings(language: 'en', userName: ''),
      );
    });

    tearDown(() async {
      scanService.dispose();
      await settingsStore.flush();
      settingsStore.dispose();
    });

    testWidgets(
      'noFolders state saves entered name, forwards Add folder CTA, and transitions to emptyLibrary',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ctrl = WelcomeController(
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
          directoryPicker: () async => r'D:\Music',
        );
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          _wrapWelcome(
            settingsStore: settingsStore,
            child: V2WelcomeScreen(controller: ctrl),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('v2_welcome_card')), findsOneWidget);
        expect(find.text('Welcome to Aestheticy'), findsOneWidget);
        expect(find.byKey(const Key('v2_welcome_name_field')), findsOneWidget);
        expect(find.byKey(const Key('v2_welcome_drop_hint')), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('v2_welcome_name_field')),
          'Mido',
        );
        await tester.tap(find.byKey(const Key('v2_welcome_add_folder_button')));
        await tester.pumpAndSettle();
        await settingsStore.flush();

        expect(settingsStore.settings.userName, 'Mido');
        expect(scanService.addCalls, 1);
        expect(ctrl.state.phase, WelcomePhase.emptyLibrary);
        expect(find.byKey(const Key('v2_welcome_empty_library_notice')), findsOneWidget);
        expect(find.byKey(const Key('v2_welcome_rescan_button')), findsOneWidget);
        expect(find.byKey(const Key('v2_welcome_name_field')), findsNothing);

        await tester.tap(find.byKey(const Key('v2_welcome_rescan_button')));
        await tester.pumpAndSettle();
        expect(scanService.rescanCalls, 1);
      },
    );

    testWidgets(
      'scanning state renders V2Progress card with localized counts and Cancel button',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ctrl = WelcomeController(
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
        );
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          _wrapWelcome(
            settingsStore: settingsStore,
            child: V2WelcomeScreen(controller: ctrl),
          ),
        );
        await tester.pumpAndSettle();

        scanService.simulateScanning(
          scanning: true,
          progress: const ScanProgress(found: 200, processed: 120, errors: 3),
        );
        await tester.pump();

        expect(find.byKey(const Key('v2_welcome_scan_progress')), findsOneWidget);
        expect(find.text('Scanning your music'), findsOneWidget);
        expect(find.text('60%'), findsOneWidget);
        expect(find.textContaining('200 tracks found'), findsOneWidget);
        expect(find.textContaining('3 skipped'), findsOneWidget);

        // Cancel button cancels active scan
        await tester.tap(find.text('Cancel'));
        await tester.pump();
        expect(scanService.cancelCalls, 1);
        expect(find.byKey(const Key('v2_welcome_scan_progress')), findsNothing);
      },
    );

    testWidgets(
      'scanError state renders V2ErrorState.inline with localized error message and Retry',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        scanService.nextAddError = const ValidationFailure(
          code: 'folder_duplicate',
          messageKey: 'error.folderAlreadyAdded',
        );

        final ctrl = WelcomeController(
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
          directoryPicker: () async => r'D:\Music',
        );
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          _wrapWelcome(
            settingsStore: settingsStore,
            child: V2WelcomeScreen(controller: ctrl),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('v2_welcome_add_folder_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('v2_welcome_scan_error')), findsOneWidget);
        expect(
          find.text(AppStrings.t('error.folderAlreadyAdded', language: 'en')),
          findsOneWidget,
        );

        // Retry invokes addFolder again
        scanService.nextAddError = null;
        await tester.tap(find.text(AppStrings.t('common.retry', language: 'en')));
        await tester.pumpAndSettle();
        expect(scanService.addCalls, 2);
        expect(find.byKey(const Key('v2_welcome_scan_error')), findsNothing);
      },
    );

    testWidgets(
      'RTL mirrors header logo and CTA alignment, formats Arabic-Indic digits, and shows drag-hover hint',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final arStore = SettingsStore(
          initialSettings: const AppSettings(
            language: 'ar',
            arabicNumerals: true,
            userName: '',
          ),
        );
        addTearDown(() async {
          await arStore.flush();
          arStore.dispose();
        });

        final ctrl = WelcomeController(
          repository: repo,
          scanService: scanService,
          settingsStore: arStore,
        );
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          _wrapWelcome(
            settingsStore: arStore,
            language: 'ar',
            child: V2WelcomeScreen(
              controller: ctrl,
              isDragHovering: true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final cardRect = tester.getRect(find.byKey(const Key('v2_welcome_card')));
        final logoRect =
            tester.getRect(find.byKey(const Key('v2_welcome_logo_mark')));
        final ctaRect = tester
            .getRect(find.byKey(const Key('v2_welcome_add_folder_button')));

        // In RTL, logo starts on the right half and end-aligned CTA is on the left half
        expect(logoRect.center.dx, greaterThan(cardRect.center.dx));
        expect(ctaRect.center.dx, lessThan(cardRect.center.dx));
        expect(
          find.text(AppStrings.t('drop.addFolderTitle', language: 'ar')),
          findsOneWidget,
        );

        // Scanning progress uses Arabic-Indic digits
        scanService.simulateScanning(
          scanning: true,
          progress: const ScanProgress(found: 100, processed: 45, errors: 0),
        );
        await tester.pump();
        expect(find.text('٤٥%'), findsOneWidget);
        expect(find.textContaining('١٠٠'), findsOneWidget);
      },
    );

    testWidgets(
      'keyboard Tab order moves cleanly from name input to Add folder CTA',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final nameFocus = FocusNode(debugLabel: 'WelcomeNameFocus');
        addTearDown(nameFocus.dispose);

        final ctrl = WelcomeController(
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
          directoryPicker: () async => r'D:\Music',
        );
        addTearDown(ctrl.dispose);

        await tester.pumpWidget(
          _wrapWelcome(
            settingsStore: settingsStore,
            child: V2WelcomeScreen(
              controller: ctrl,
              nameFocusNode: nameFocus,
            ),
          ),
        );
        await tester.pumpAndSettle();

        nameFocus.requestFocus();
        await tester.pump();
        expect(nameFocus.hasFocus, isTrue);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        final buttonElement = tester
            .element(find.byKey(const Key('v2_welcome_add_folder_button')));
        final primary = FocusManager.instance.primaryFocus;
        var focusInsideButton = false;
        primary?.context?.visitAncestorElements((el) {
          if (el == buttonElement) {
            focusInsideButton = true;
            return false;
          }
          return true;
        });
        expect(focusInsideButton, isTrue);
      },
    );

    testWidgets(
      'uses 0 BackdropFilters and renders cleanly across all 5 themes',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final ctrl = WelcomeController(
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
        );
        addTearDown(ctrl.dispose);

        for (final themeId in V2ThemeId.values) {
          await tester.pumpWidget(
            _wrapWelcome(
              settingsStore: settingsStore,
              themeId: themeId,
              child: V2WelcomeScreen(controller: ctrl),
            ),
          );
          await tester.pump();
          expect(find.byType(BackdropFilter), findsNothing);
          expect(tester.takeException(), isNull, reason: 'Theme $themeId failed');
        }
      },
    );

    testWidgets(
      'no overflow at 1000x600, 1280x720, 1440x900, 1920x1080 in EN and AR across all states',
      (tester) async {
        const sizes = [
          Size(1000, 600),
          Size(1280, 720),
          Size(1440, 900),
          Size(1920, 1080),
        ];
        const languages = ['en', 'ar'];

        final ctrl = WelcomeController(
          repository: repo,
          scanService: scanService,
          settingsStore: settingsStore,
          directoryPicker: () async => r'D:\Music',
        );
        addTearDown(ctrl.dispose);

        for (final lang in languages) {
          final store = SettingsStore(
            initialSettings: AppSettings(
              language: lang,
              arabicNumerals: lang == 'ar',
            ),
          );
          addTearDown(() async {
            await store.flush();
            store.dispose();
          });

          for (final size in sizes) {
            await tester.binding.setSurfaceSize(size);

            // noFolders
            scanService.simulateScanning(scanning: false);
            await tester.pumpWidget(
              _wrapWelcome(
                settingsStore: store,
                language: lang,
                child: V2WelcomeScreen(controller: ctrl),
              ),
            );
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'noFolders $size ($lang)');

            // scanning
            scanService.simulateScanning(
              scanning: true,
              progress: const ScanProgress(found: 150, processed: 75, errors: 1),
            );
            await tester.pump();
            expect(tester.takeException(), isNull, reason: 'scanning $size ($lang)');
          }
        }
        await tester.binding.setSurfaceSize(null);
      },
    );

    testWidgets(
      'V2ShellGallery hosts V2WelcomeScreen in V2Shell Home destination and switches states cleanly',
      (tester) async {
        await tester.binding.setSurfaceSize(const Size(1440, 900));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            debugShowCheckedModeBanner: false,
            home: V2ShellGallery(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(V2WelcomeScreen), findsOneWidget);
        expect(
          find.byKey(const Key('v2_welcome_gallery_state_switcher')),
          findsOneWidget,
        );

        await tester.tap(
          find.text(AppStrings.t('welcome.statePreviewScanning', language: 'en')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_welcome_scan_progress')), findsOneWidget);

        await tester.tap(
          find.text(AppStrings.t('welcome.statePreviewError', language: 'en')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('v2_welcome_scan_error')), findsOneWidget);

        await tester.tap(
          find.text(AppStrings.t('welcome.statePreviewEmpty', language: 'en')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('v2_welcome_empty_library_notice')),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}

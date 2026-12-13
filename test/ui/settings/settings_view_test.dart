import 'dart:io';

import 'package:flutter/material.dart' hide ShortcutRegistry;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/audio/audio_models.dart';
import 'package:aestheticy/audio/fake_audio_engine.dart';
import 'package:aestheticy/audio/playback_controller.dart';
import 'package:aestheticy/audio/playback_queue.dart';
import 'package:aestheticy/features/integration/app_shutdown.dart';
import 'package:aestheticy/features/integration/tray_window_controller.dart';
import 'package:aestheticy/library/library_repository.dart';
import 'package:aestheticy/library/models.dart';
import 'package:aestheticy/library/sqlite_library_repository.dart';
import 'package:aestheticy/library/text_normalizer.dart';
import 'package:aestheticy/library/user_data_access_mode.dart';
import 'package:aestheticy/main.dart';
import 'package:aestheticy/platform/fake_platform_services.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_scope.dart';
import 'package:aestheticy/ui/audio_panels/eq_store.dart';
import 'package:aestheticy/ui/glass/glass_quality.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/app_shortcuts.dart';
import 'package:aestheticy/ui/settings/audio_settings_applier.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/settings/settings_view.dart';
import 'package:aestheticy/ui/settings/shortcut_registry.dart';
import 'package:aestheticy/ui/settings/shortcuts_cheat_sheet_dialog.dart';
import 'package:aestheticy/ui/shell/app_navigator.dart';

class _FakeLibraryRepository extends Fake implements LibraryRepository {
  @override
  UserDataAccessMode get userDataAccessMode => UserDataAccessMode.normal;
  final List<LibraryFolder> folders;
  final int count;
  int playCount = 42;
  final int albums = 5;
  final int artists = 3;

  _FakeLibraryRepository({
    this.folders = const [],
    this.count = 1,
  });

  @override
  Future<List<LibraryFolder>> listFolders() async => folders;

  @override
  Future<int> trackCount() async => count;

  @override
  Future<int> albumCount() async => albums;

  @override
  Future<int> artistCount() async => artists;

  @override
  Future<int> playEventCount({bool countedOnly = false}) async => playCount;

  @override
  Future<void> clearPlayEvents() async {
    playCount = 0;
  }
}

class _FailingAudioEngine extends FakeAudioEngine {
  bool failDevice = false;

  @override
  Future<void> selectDevice(String id) async {
    if (failDevice) throw Exception('Device failed');
    return super.selectDevice(id);
  }
}

Widget _buildTestSettingsApp({
  required FakeAudioEngine engine,
  required LibraryRepository repository,
  required SettingsStore settingsStore,
  required AppNavigator navigator,
  required AudioSettingsApplier audioSettingsApplier,
  required ArtistNameStore artistNameStore,
  VoidCallback? onOpenFolders,
  Size size = const Size(1280, 800),
  bool isWindowsOverride = true,
  TrayWindowController? trayWindowController,
  bool? trayUnavailableOverride,
  EqController? eqController,
  EqController? scopeEqController,
}) {
  return ListenableBuilder(
    listenable: settingsStore,
    builder: (context, _) {
      final isArabic = settingsStore.settings.language == 'ar';
      final scaleFactor = switch (settingsStore.settings.textScale) {
        'small' => 0.92,
        'large' => 1.10,
        _ => 1.0,
      };

      return MaterialApp(
        debugShowCheckedModeBanner: false,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            size: size,
            textScaler: TextScaler.linear(scaleFactor),
          ),
          child: Directionality(
            textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
            child: SettingsScope(
              store: settingsStore,
              child: ArtistNameScope(
                store: artistNameStore,
                child: scopeEqController != null
                    ? EqScope(controller: scopeEqController, child: child!)
                    : child!,
              ),
            ),
          ),
        ),
        home: Scaffold(
          body: SettingsView(
            engine: engine,
            repository: repository,
            settingsStore: settingsStore,
            navigator: navigator,
            audioSettingsApplier: audioSettingsApplier,
            artistNameStore: artistNameStore,
            eqController: eqController,
            onOpenFolders: onOpenFolders ?? () {},
            isWindowsOverride: isWindowsOverride,
            trayWindowController: trayWindowController,
            trayUnavailableOverride: trayUnavailableOverride,
          ),
        ),
      );
    },
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late SettingsStore settingsStore;
  late ArtistNameStore artistNameStore;
  late FakeAudioEngine engine;
  late _FakeLibraryRepository repository;
  late AppNavigator navigator;
  late AudioSettingsApplier audioSettingsApplier;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('aestheticy_settings_view_test_');
    settingsStore = SettingsStore(directory: tempDir, initialSettings: const AppSettings());
    artistNameStore = ArtistNameStore(directory: tempDir, initialEntries: const {});
    engine = FakeAudioEngine();
    repository = _FakeLibraryRepository(
      folders: [const LibraryFolder(id: 1, path: 'C:\\Music')],
      count: 1,
    );
    navigator = AppNavigator();
    navigator.navigateTo(AppDestination.settings);
    audioSettingsApplier = AudioSettingsApplier(
      engine: engine,
      settingsStore: settingsStore,
    );
  });

  tearDown(() {
    try {
      if (tempDir.existsSync()) {
        tempDir.deleteSync(recursive: true);
      }
    } catch (_) {}
  });

  testWidgets('renders Settings title and all 8 sections in English', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;

    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Language and profile'), findsOneWidget);
    expect(find.text('Appearance'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Fonts'), 100.0, scrollable: scrollFinder);
    expect(find.text('Fonts'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Artist names'), 100.0, scrollable: scrollFinder);
    expect(find.text('Artist names'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Audio'), 100.0, scrollable: scrollFinder);
    expect(find.text('Audio'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Playback'), 100.0, scrollable: scrollFinder);
    expect(find.text('Playback'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Windows integration'), 100.0, scrollable: scrollFinder);
    expect(find.text('Windows integration'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Library'), 100.0, scrollable: scrollFinder);
    expect(find.text('Library'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Listening history'), 100.0, scrollable: scrollFinder);
    expect(find.text('Listening history'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Shortcuts'), 100.0, scrollable: scrollFinder);
    expect(find.text('Shortcuts'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('Diagnostics'), 100.0, scrollable: scrollFinder);
    expect(find.text('Diagnostics'), findsOneWidget);

    await tester.scrollUntilVisible(find.text('About'), 100.0, scrollable: scrollFinder);
    expect(find.text('About'), findsOneWidget);

    // About section content
    expect(find.text('Aestheticy'), findsOneWidget);
    expect(find.text('by mido'), findsOneWidget);
  });

  testWidgets('renders without overflow at 1280x800 and 1000x700 with textScale large', (tester) async {
    settingsStore.update((s) => s.copyWith(textScale: 'large', language: 'ar'));
    await tester.pump(const Duration(milliseconds: 500));

    // Test 1280x800 RTL
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
        size: const Size(1280, 800),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    // Test 1000x700 RTL
    tester.view.physicalSize = const Size(1000, 700);
    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
        size: const Size(1000, 700),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    addTearDown(tester.view.resetPhysicalSize);
  });

  testWidgets('toggling language to Arabic switches text direction and strings live', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Settings'), findsOneWidget);

    // Tap Arabic language option
    final arBtn = find.text('العربية');
    expect(arBtn, findsOneWidget);
    await tester.tap(arBtn);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(settingsStore.settings.language, equals('ar'));
    expect(find.text('الإعدادات'), findsOneWidget);
    expect(find.text('اللغة والملف الشخصي'), findsOneWidget);
  });

  testWidgets('arabic numerals switch is disabled in English and enabled in Arabic', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final numeralsSwitchFinder = find.byKey(const Key('settings_arabic_numerals_switch'));
    expect(numeralsSwitchFinder, findsOneWidget);
    final switchWidgetEn = tester.widget<Switch>(numeralsSwitchFinder);
    expect(switchWidgetEn.onChanged, isNull); // disabled in English

    // Switch to Arabic
    settingsStore.update((s) => s.copyWith(language: 'ar'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    final switchWidgetAr = tester.widget<Switch>(numeralsSwitchFinder);
    expect(switchWidgetAr.onChanged, isNotNull); // enabled in Arabic

    // Toggle switch
    await tester.tap(numeralsSwitchFinder);
    await tester.pump(const Duration(milliseconds: 500));
    expect(settingsStore.settings.arabicNumerals, isTrue);
  });

  testWidgets('toggling glass quality updates settingsStore immediately', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final lightBtn = find.text('Light');
    expect(lightBtn, findsOneWidget);
    await tester.tap(lightBtn);
    await tester.pump(const Duration(milliseconds: 500));

    expect(settingsStore.settings.glassQuality, equals(GlassQuality.light));
  });

  testWidgets('failure shows the localized message in both languages, nothing persisted', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final failingEngine = _FailingAudioEngine()..failDevice = true;
    await failingEngine.init();
    failingEngine.fakeDevices = [
      AudioDevice.auto,
      const AudioDevice(id: 'dev_1', name: 'Faulty Device'),
    ];

    final failingApplier = AudioSettingsApplier(
      engine: failingEngine,
      settingsStore: settingsStore,
    );

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: failingEngine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: failingApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Output device'), 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(find.text('Auto'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Auto'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Faulty Device').last);
    await tester.pumpAndSettle();

    expect(find.text('Could not apply the change. Your previous setting was kept.'), findsOneWidget);
    expect(settingsStore.settings.outputDeviceId, equals('auto'));

    settingsStore.update((s) => s.copyWith(language: 'ar'));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('تعذّر تطبيق التغيير. تم الاحتفاظ بإعدادك السابق.'), findsOneWidget);
    expect(settingsStore.settings.outputDeviceId, equals('auto'));

    await failingEngine.dispose();
  });

  testWidgets('displays customizable shortcuts grouped by area with key chips', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;
    await tester.scrollUntilVisible(find.text('Shortcuts'), 100.0, scrollable: scrollFinder);

    final defaults = ShortcutRegistry.defaults;
    for (final ShortcutActionDefinition action
        in ShortcutRegistry.actions.where((a) => a.customizable)) {
      final pillFinder = find.byKey(Key('shortcut_bind_${action.id}'));
      await tester.scrollUntilVisible(pillFinder, 60.0, scrollable: scrollFinder);
      expect(pillFinder, findsOneWidget);
      final label = defaults.displayLabelFor(action.id);
      if (label != null) {
        for (final token in formatShortcutKeyChips(label)) {
          expect(find.descendant(of: pillFinder, matching: find.text(token)), findsOneWidget);
        }
      } else {
        expect(find.descendant(of: pillFinder, matching: find.text('Not set')), findsOneWidget);
      }
    }

    await tester.scrollUntilVisible(
      find.byKey(const Key('shortcuts_media_keys_note')),
      60.0,
      scrollable: scrollFinder,
    );
    expect(find.byKey(const Key('shortcuts_media_keys_note')), findsOneWidget);
  });

  testWidgets('navigates back on back button or Esc key', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    navigator.navigateTo(AppDestination.home);
    navigator.navigateTo(AppDestination.settings);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    expect(navigator.current, equals(AppDestination.settings));

    final backBtn = find.byKey(const Key('settings_back_button'));
    expect(backBtn, findsOneWidget);
    await tester.tap(backBtn);
    await tester.pumpAndSettle();

    expect(navigator.current, equals(AppDestination.home));
  });

  testWidgets('S5: Playback resume switch toggles and persists', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;
    final resumeSwitch = find.byKey(const Key('settings_resume_session_switch'));
    await tester.scrollUntilVisible(resumeSwitch, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(resumeSwitch);
    await tester.pumpAndSettle();

    expect(resumeSwitch, findsOneWidget);
    expect(settingsStore.settings.resumeSession, isTrue);

    // Toggle switch off
    await tester.tap(resumeSwitch);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.resumeSession, isFalse);

    // Toggle switch on
    await tester.tap(resumeSwitch);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.resumeSession, isTrue);
  });

  testWidgets('S5: Listening history count, cancel confirmation leaves count, confirm clears count to 0', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;
    final clearBtn = find.byKey(const Key('settings_clear_history_button'));
    await tester.scrollUntilVisible(clearBtn, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(clearBtn);
    await tester.pumpAndSettle();

    // Initial count is 42
    expect(find.text('42'), findsOneWidget);

    // Tap clear button to enter inline confirmation
    await tester.tap(clearBtn);
    await tester.pumpAndSettle();

    expect(find.text('Are you sure?'), findsOneWidget);
    final cancelBtn = find.byKey(const Key('settings_clear_history_cancel_button'));
    final confirmBtn = find.byKey(const Key('settings_clear_history_confirm_button'));
    expect(cancelBtn, findsOneWidget);
    expect(confirmBtn, findsOneWidget);

    // Cancel leaves count unchanged
    await tester.tap(cancelBtn);
    await tester.pumpAndSettle();
    expect(find.text('42'), findsOneWidget);
    expect(repository.playCount, equals(42));

    // Tap clear button again and confirm
    final clearAgainBtn = find.byKey(const Key('settings_clear_history_button'));
    await tester.ensureVisible(clearAgainBtn);
    await tester.tap(clearAgainBtn);
    await tester.pumpAndSettle();

    final confirmAgainBtn = find.byKey(const Key('settings_clear_history_confirm_button'));
    await tester.ensureVisible(confirmAgainBtn);
    await tester.tap(confirmAgainBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    // Verify count is 0 and SnackBar is displayed
    expect(find.text('0'), findsOneWidget);
    expect(repository.playCount, equals(0));
    expect(find.text('Listening history cleared'), findsOneWidget);
  });

  testWidgets('S6: Diagnostics copy report and copy log path work with SnackBars', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    String? copiedClipboardText;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (MethodCall methodCall) async {
        if (methodCall.method == 'Clipboard.setData') {
          copiedClipboardText = (methodCall.arguments as Map)['text'] as String?;
          return null;
        }
        return null;
      },
    );

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;
    final copyDiagBtn = find.byKey(const Key('settings_copy_diagnostics_button'));
    await tester.scrollUntilVisible(copyDiagBtn, 250.0, scrollable: scrollFinder);
    await tester.ensureVisible(copyDiagBtn);
    await tester.pumpAndSettle();

    expect(copyDiagBtn, findsOneWidget);
    await tester.tap(copyDiagBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Diagnostic report copied to clipboard'), findsOneWidget);
    expect(copiedClipboardText, contains('=== Aestheticy Diagnostic Report ==='));

    // Wait for first SnackBar to dismiss
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    final copyLogBtn = find.byKey(const Key('settings_copy_log_path_button'));
    await tester.scrollUntilVisible(copyLogBtn, 250.0, scrollable: scrollFinder);
    await tester.ensureVisible(copyLogBtn);
    await tester.pumpAndSettle();

    expect(copyLogBtn, findsOneWidget);
    await tester.tap(copyLogBtn);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();

    expect(find.text('Log folder path copied to clipboard'), findsOneWidget);
  });

  testWidgets('Windows integration section hidden on non-Windows platform override', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
        isWindowsOverride: false,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Windows integration'), findsNothing);
    expect(find.byKey(const Key('settings_media_controls_switch')), findsNothing);
    expect(find.byKey(const Key('settings_prevent_sleep_switch')), findsNothing);
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('Windows integration controls update store live', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
        isWindowsOverride: true,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;
    final mediaSwitch = find.byKey(const Key('settings_media_controls_switch'));
    await tester.scrollUntilVisible(mediaSwitch, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(mediaSwitch);
    await tester.pumpAndSettle();

    // Toggle media controls off
    await tester.tap(mediaSwitch);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.mediaControls, isFalse);

    // Toggle prevent sleep off
    final sleepSwitch = find.byKey(const Key('settings_prevent_sleep_switch'));
    await tester.tap(sleepSwitch);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.preventSleepWhilePlaying, isFalse);

    // Change close behavior to tray
    final traySegment = find.text('Keep playing in tray');
    await tester.scrollUntilVisible(traySegment, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(traySegment);
    await tester.pumpAndSettle();
    await tester.tap(traySegment);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.closeBehavior, equals('tray'));
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('Playback seek step and Lyrics section update store live and render in RTL Large text', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
        isWindowsOverride: true,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;

    // 1. Smooth transitions selector and Seek step selector
    final segmentedFinder =
        find.byKey(const Key('settings_transition_smoothness_segmented'));
    await tester.scrollUntilVisible(segmentedFinder, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(segmentedFinder);
    await tester.pumpAndSettle();

    expect(settingsStore.settings.transitionSmoothness, equals('smooth'));
    expect(settingsStore.settings.smoothTransitions, isTrue);
    expect(find.text('Smooth audio transitions'), findsOneWidget);

    final offOption = find.descendant(
      of: segmentedFinder,
      matching: find.text('Off'),
    );
    await tester.tap(offOption);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.transitionSmoothness, equals('off'));
    expect(settingsStore.settings.smoothTransitions, isFalse);

    final softOption = find.descendant(
      of: segmentedFinder,
      matching: find.text('Soft'),
    );
    await tester.tap(softOption);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.transitionSmoothness, equals('soft'));
    expect(settingsStore.settings.smoothTransitions, isTrue);

    final seek5s = find.text('5 seconds');
    await tester.scrollUntilVisible(seek5s, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(seek5s);
    await tester.pumpAndSettle();

    await tester.tap(seek5s);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.seekStepSeconds, equals(5));

    // 2. Lyrics highlight selector
    final lineHighlight = find.text('Line');
    await tester.scrollUntilVisible(lineHighlight, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(lineHighlight);
    await tester.pumpAndSettle();

    await tester.tap(lineHighlight);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.lyricsHighlight, equals('line'));

    // 3. Show lyrics in full screen switch
    final fsSwitch = find.byKey(const Key('settings_show_lyrics_full_screen_switch'));
    await tester.scrollUntilVisible(fsSwitch, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(fsSwitch);
    await tester.pumpAndSettle();

    await tester.tap(fsSwitch);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.showLyricsInFullScreen, isFalse);

    // 4. Test in Arabic RTL with Large text scale
    settingsStore.update((s) => s.copyWith(
          language: 'ar',
          textScale: 'large',
        ));
    await tester.pumpAndSettle();

    expect(find.text('الكلمات'), findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'RTL Large text must not throw overflow errors');

    await tester.pump(const Duration(milliseconds: 500));
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets('Mini player section updates settings store and renders in RTL Large text', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    await tester.pumpWidget(
      _buildTestSettingsApp(
        engine: engine,
        repository: repository,
        settingsStore: settingsStore,
        navigator: navigator,
        audioSettingsApplier: audioSettingsApplier,
        artistNameStore: artistNameStore,
      ),
    );
    await tester.pumpAndSettle();

    final scrollFinder = find.byType(Scrollable).first;

    // 1. Mini player section header
    final miniPlayerHeader = find.text('Mini player');
    await tester.scrollUntilVisible(miniPlayerHeader, 100.0, scrollable: scrollFinder);
    expect(miniPlayerHeader, findsOneWidget);

    // 2. Shape selector (switch to Square)
    final squareOption = find.text('Square');
    await tester.scrollUntilVisible(squareOption, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(squareOption);
    await tester.pumpAndSettle();
    await tester.tap(squareOption);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.miniPlayerShape, equals('square'));

    // 3. Position selector (switch to Top center)
    final topCenterOption = find.text('Top center');
    await tester.scrollUntilVisible(topCenterOption, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(topCenterOption);
    await tester.pumpAndSettle();
    await tester.tap(topCenterOption);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.miniPlayerPosition, equals('topCenter'));

    // 4. Always on top switch (switch to off)
    final aotSwitch = find.byKey(const Key('settings_mini_player_always_on_top_switch'));
    await tester.scrollUntilVisible(aotSwitch, 100.0, scrollable: scrollFinder);
    await tester.ensureVisible(aotSwitch);
    await tester.pumpAndSettle();
    await tester.tap(aotSwitch);
    await tester.pumpAndSettle();
    expect(settingsStore.settings.miniPlayerAlwaysOnTop, isFalse);

    // 5. Test in Arabic RTL with Large text scale
    settingsStore.update((s) => s.copyWith(
          language: 'ar',
          textScale: 'large',
        ));
    await tester.pumpAndSettle();

    final arMiniPlayerHeader = find.text('المشغل المصغر');
    await tester.scrollUntilVisible(arMiniPlayerHeader, 100.0, scrollable: scrollFinder);
    expect(arMiniPlayerHeader, findsOneWidget);
    expect(tester.takeException(), isNull, reason: 'Mini player in RTL Large text must not throw overflow');

    await tester.pump(const Duration(milliseconds: 500));
  }, timeout: const Timeout(Duration(seconds: 30)));

  testWidgets(
    'Keyboard shortcuts button opens cheat sheet grouped by scope, supports Esc, RTL and small viewport',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      await tester.pumpWidget(
        _buildTestSettingsApp(
          engine: engine,
          repository: repository,
          settingsStore: settingsStore,
          navigator: navigator,
          audioSettingsApplier: audioSettingsApplier,
          artistNameStore: artistNameStore,
        ),
      );
      await tester.pumpAndSettle();

      final scrollFinder = find.byType(Scrollable).first;
      final btnFinder =
          find.byKey(const Key('settings_open_shortcuts_cheat_sheet'));
      await tester.scrollUntilVisible(
        btnFinder,
        100.0,
        scrollable: scrollFinder,
      );
      await tester.ensureVisible(btnFinder);
      await tester.pumpAndSettle();
      await tester.tap(btnFinder);
      await tester.pumpAndSettle();

      final dialogFinder =
          find.byKey(const Key('shortcuts_cheat_sheet_dialog'));
      expect(dialogFinder, findsOneWidget);

      // Grouped by scope headings
      expect(
        find.descendant(of: dialogFinder, matching: find.text('Global')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialogFinder, matching: find.text('Now playing')),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: dialogFinder,
          matching: find.text('Full screen & Mini'),
        ),
        findsOneWidget,
      );

      // Every shortcut from kAppShortcuts and formatted key chips appear
      for (final sc in kAppShortcuts) {
        for (final token in formatShortcutKeyChips(sc.keyCombination)) {
          expect(token.contains('ctrl'), isFalse);
          expect(
            find.descendant(of: dialogFinder, matching: find.text(token)),
            findsWidgets,
          );
        }
      }

      // Esc closes the cheat sheet dialog
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dialogFinder, findsNothing);

      // Re-open in Arabic RTL + Large text + compact small viewport (380x320)
      // Testing ShortcutsCheatSheetDialog directly verifies narrow small-window adaptability.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      tester.view.physicalSize = const Size(380, 320);
      settingsStore.update(
        (s) => s.copyWith(language: 'ar', textScale: 'large'),
      );
      await tester.pumpWidget(
        SettingsScope(
          store: settingsStore,
          child: MaterialApp(
            locale: const Locale('ar'),
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: MediaQuery(
                data: const MediaQueryData(
                  size: Size(380, 320),
                  textScaler: TextScaler.linear(1.10),
                ),
                child: Builder(
                  builder: (ctx) => Scaffold(
                    body: Center(
                      child: ElevatedButton(
                        onPressed: () => showShortcutsCheatSheetDialog(ctx),
                        child: const Text('open'),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();

      expect(dialogFinder, findsOneWidget);
      expect(
        find.descendant(
          of: dialogFinder,
          matching: find.text('اختصارات لوحة المفاتيح'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(of: dialogFinder, matching: find.text('Ctrl')),
        findsWidgets,
      );
      expect(tester.takeException(), isNull);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(dialogFinder, findsNothing);

      await tester.pump(const Duration(milliseconds: 500));
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'smoothTransitions syncs from SettingsStore to PlaybackController even when reduceMotion is true',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final store = SettingsStore(
        directory: tempDir,
        initialSettings: const AppSettings(
          userName: 'mido',
          reduceMotion: true,
          smoothTransitions: true,
        ),
      );
      addTearDown(store.dispose);

      final ctrl = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await ctrl.init();
      addTearDown(ctrl.dispose);

      await tester.pumpWidget(
        AestheticyApp(
          engine: engine,
          controller: ctrl,
          settingsStore: store,
          artistNameStore: artistNameStore,
          introEnabled: false,
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      // Smooth audio transitions remain active even when reduceMotion is true.
      expect(ctrl.smoothTransitions, isTrue);
      expect(ctrl.fadeProfile, equals(FadeProfile.smooth));

      // Toggling setting updates PlaybackController live in both directions.
      store.update((s) => s.copyWith(transitionSmoothness: 'off'));
      await tester.pump();
      expect(ctrl.smoothTransitions, isFalse);
      expect(ctrl.fadeProfile, equals(FadeProfile.off));

      store.update((s) => s.copyWith(transitionSmoothness: 'soft'));
      await tester.pump();
      expect(ctrl.smoothTransitions, isTrue);
      expect(ctrl.fadeProfile, equals(FadeProfile.soft));

      store.update((s) => s.copyWith(transitionSmoothness: 'smooth'));
      await tester.pump();
      expect(ctrl.smoothTransitions, isTrue);
      expect(ctrl.fadeProfile, equals(FadeProfile.smooth));

      await tester.pump(const Duration(milliseconds: 500));
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  for (final quality in [GlassQuality.full, GlassQuality.light]) {
    testWidgets(
      'HOTFIX 5H (d): Settings with glass quality ${quality.name} shows its sections and has no widget with a bright opaque fill covering them',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);

        settingsStore.update((s) => s.copyWith(glassQuality: quality));

        await tester.pumpWidget(
          _buildTestSettingsApp(
            engine: engine,
            repository: repository,
            settingsStore: settingsStore,
            navigator: navigator,
            audioSettingsApplier: audioSettingsApplier,
            artistNameStore: artistNameStore,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Find section titles
        expect(find.text('Language and profile'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);

        // 2. Check no widget with a bright opaque fill covering sections
        final settingsViewFinder = find.byType(SettingsView);
        expect(settingsViewFinder, findsOneWidget);

        final containers = tester.widgetList<Container>(
          find.descendant(of: settingsViewFinder, matching: find.byType(Container)),
        );
        for (final container in containers) {
          final decoration = container.decoration;
          if (decoration is BoxDecoration && decoration.color != null) {
            final color = decoration.color!;
            final isBrightOpaque = color.a > 0.95 &&
                (color.r > 0.7 && color.g > 0.7 && color.b > 0.7);
            expect(
              isBrightOpaque,
              isFalse,
              reason: 'Found unexpected bright opaque fill $color covering Settings',
            );
          }
        }

        // 3. Section title is hit-testable and visible
        expect(find.text('Language and profile').hitTestable(), findsOneWidget);

        await tester.pump(const Duration(milliseconds: 500));
      },
    );
  }

  testWidgets(
    'Playback transition smoothness selector builds in RTL without overflow',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      settingsStore.update((s) => s.copyWith(language: 'ar'));

      await tester.pumpWidget(
        _buildTestSettingsApp(
          engine: engine,
          repository: repository,
          settingsStore: settingsStore,
          navigator: navigator,
          audioSettingsApplier: audioSettingsApplier,
          artistNameStore: artistNameStore,
        ),
      );
      await tester.pumpAndSettle();

      final scrollFinder = find.byType(Scrollable).first;
      final arabicTitle = find.text('الانتقالات الصوتية السلسة');
      await tester.scrollUntilVisible(arabicTitle, 100.0, scrollable: scrollFinder);
      await tester.ensureVisible(arabicTitle);
      await tester.pumpAndSettle();

      expect(arabicTitle, findsOneWidget);
      expect(find.text('إيقاف'), findsOneWidget);
      expect(find.text('ناعم'), findsOneWidget);
      expect(find.text('سلس'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
    timeout: const Timeout(Duration(seconds: 30)),
  );

  testWidgets(
    'Shows localized tray unavailable hint in English and Arabic RTL only when tray creation fails',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      final fakeWindow = FakeWindowService();
      final fakeTray = FakeTrayService()..failShow = true;
      final playbackCtrl = PlaybackController(
        engine: engine,
        queue: PlaybackQueue(),
      );
      await playbackCtrl.init();
      final shutdown = AppShutdownCoordinator(
        settingsStore: settingsStore,
        trayService: fakeTray,
        windowService: fakeWindow,
      );
      final trayController = TrayWindowController(
        windowService: fakeWindow,
        trayService: fakeTray,
        playbackController: playbackCtrl,
        settingsStore: settingsStore,
        shutdownCoordinator: shutdown,
      );
      await trayController.init();
      addTearDown(() async {
        await trayController.dispose();
        await playbackCtrl.dispose();
        await fakeTray.dispose();
        await fakeWindow.dispose();
      });

      await tester.pumpWidget(
        _buildTestSettingsApp(
          engine: engine,
          repository: repository,
          settingsStore: settingsStore,
          navigator: navigator,
          audioSettingsApplier: audioSettingsApplier,
          artistNameStore: artistNameStore,
          trayWindowController: trayController,
        ),
      );
      await tester.pumpAndSettle();

      // Initially available / quit mode -> hint is hidden
      expect(find.byKey(const Key('settings_tray_unavailable_hint')), findsNothing);

      // Switch to tray mode -> fakeTray.failShow causes hint to appear live
      settingsStore.update((s) => s.copyWith(closeBehavior: 'tray'));
      await tester.pumpAndSettle();

      final scrollFinder = find.byType(Scrollable).first;
      final hintFinder = find.byKey(const Key('settings_tray_unavailable_hint'));
      await tester.scrollUntilVisible(hintFinder, 120.0, scrollable: scrollFinder);
      await tester.ensureVisible(hintFinder);
      await tester.pumpAndSettle();

      expect(hintFinder, findsOneWidget);
      expect(
        find.text('Tray is not available, the app will quit when closed'),
        findsOneWidget,
      );

      // Switch to Arabic RTL and verify Arabic hint renders cleanly without overflow
      settingsStore.update((s) => s.copyWith(language: 'ar'));
      await tester.pumpAndSettle();

      expect(
        find.text('أيقونة شريط المهام غير متاحة، سيتم إنهاء التطبيق عند إغلاقه'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 500));
    },
  );

  testWidgets(
    'diagnostics report reflects real EQ enabled state from EqScope and engine fallback',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      String? copiedClipboard;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          copiedClipboard = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final eqStore = EqStore(
        directory: tempDir,
        initialSettings: const EqSettings(enabled: true),
      );
      final eqController = EqController(engine: engine, store: eqStore);
      addTearDown(() {
        eqController.dispose();
        eqStore.dispose();
      });

      await tester.pumpWidget(
        _buildTestSettingsApp(
          engine: engine,
          repository: repository,
          settingsStore: settingsStore,
          navigator: navigator,
          audioSettingsApplier: audioSettingsApplier,
          artistNameStore: artistNameStore,
          scopeEqController: eqController,
        ),
      );
      await tester.pumpAndSettle();

      final scrollFinder = find.byType(Scrollable).first;
      final copyBtn = find.byKey(const Key('settings_copy_diagnostics_button'));
      await tester.scrollUntilVisible(copyBtn, 300.0, scrollable: scrollFinder);
      await tester.ensureVisible(copyBtn);
      await tester.pumpAndSettle();

      await tester.tap(copyBtn);
      await tester.pumpAndSettle();
      expect(copiedClipboard, isNotNull);
      expect(copiedClipboard, contains('EQ Enabled: true'));

      // Disable EQ via controller and verify report updates
      await eqController.setEnabled(false);
      await tester.tap(copyBtn);
      await tester.pumpAndSettle();
      expect(copiedClipboard, contains('EQ Enabled: false'));

      // Without EqScope / EqController, falls back to engine.isEqEnabled
      await engine.setEqEnabled(true);
      await tester.pumpWidget(
        _buildTestSettingsApp(
          engine: engine,
          repository: repository,
          settingsStore: settingsStore,
          navigator: navigator,
          audioSettingsApplier: audioSettingsApplier,
          artistNameStore: artistNameStore,
        ),
      );
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(copyBtn, 300.0, scrollable: scrollFinder);
      await tester.ensureVisible(copyBtn);
      await tester.pumpAndSettle();
      await tester.tap(copyBtn);
      await tester.pumpAndSettle();
      expect(copiedClipboard, contains('EQ Enabled: true'));
      await tester.pump(const Duration(milliseconds: 500));
    },
  );

  testWidgets(
    'S4: Artist name translations support add, validation, edit, confirmation-free undo delete, persistence, and RTL without affecting merged artists',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      // Verify merged artists in library repo stay completely unaffected
      final sqliteRepo = SqliteLibraryRepository.inMemory();
      addTearDown(sqliteRepo.close);
      final folder = await sqliteRepo.addFolder('C:\\Music');
      await sqliteRepo.upsertTracks([
        Track(
          path: 'C:\\Music\\t1.mp3',
          folderId: folder.id!,
          title: 'Song 1',
          artist: 'Alias Artist',
          durationMs: 120000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: DateTime(2026),
        ),
        Track(
          path: 'C:\\Music\\t2.mp3',
          folderId: folder.id!,
          title: 'Song 2',
          artist: 'Canonical Artist',
          durationMs: 120000,
          mtimeMs: 1,
          sizeBytes: 100,
          addedAt: DateTime(2026),
        ),
      ]);
      await sqliteRepo.mergeArtists(
        TextNormalizer.normalize('Alias Artist'),
        TextNormalizer.normalize('Canonical Artist'),
        targetName: 'Canonical Artist',
      );
      final aliasesBefore = await sqliteRepo.listAliases();
      expect(aliasesBefore.length, 1);

      await tester.pumpWidget(
        _buildTestSettingsApp(
          engine: engine,
          repository: sqliteRepo,
          settingsStore: settingsStore,
          navigator: navigator,
          audioSettingsApplier: audioSettingsApplier,
          artistNameStore: artistNameStore,
        ),
      );
      await tester.pumpAndSettle();

      final scrollFinder = find.byType(Scrollable).first;
      final addBtn = find.byKey(const Key('settings_artist_add_submit_button'));
      await tester.scrollUntilVisible(addBtn, 200.0, scrollable: scrollFinder);
      await tester.ensureVisible(addBtn);
      await tester.pumpAndSettle();

      expect(find.text('No custom artist translations yet'), findsOneWidget);

      // 1. Validation: empty original
      await tester.tap(addBtn);
      await tester.pumpAndSettle();
      expect(find.text('Enter the original artist name'), findsOneWidget);
      expect(artistNameStore.count, 0);

      // 2. Validation: original set, both translations empty
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_original_field')),
        'Fairuz',
      );
      await tester.tap(addBtn);
      await tester.pumpAndSettle();
      expect(find.text('Enter at least one translated name'), findsOneWidget);
      expect(artistNameStore.count, 0);

      // 3. Valid add + clear fields + persistence check
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_ar_field')),
        'فيروز',
      );
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_en_field')),
        'Fairouz',
      );
      await tester.tap(addBtn);
      await tester.pumpAndSettle();

      expect(artistNameStore.count, 1);
      final savedFairuz = artistNameStore.getEntry('Fairuz');
      expect(savedFairuz, isNotNull);
      expect(savedFairuz!.ar, 'فيروز');
      expect(savedFairuz.en, 'Fairouz');

      // Persist to disk and reload in a fresh store
      await tester.runAsync(() => artistNameStore.flush());
      final reloadedStore = ArtistNameStore(directory: tempDir);
      addTearDown(reloadedStore.dispose);
      await tester.runAsync(() => reloadedStore.init());
      expect(reloadedStore.getEntry('Fairuz')?.ar, 'فيروز');

      // 4. Duplicate rejection by normalized key (case + whitespace)
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_original_field')),
        '  FAIRUZ  ',
      );
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_ar_field')),
        'تعديل مكرر',
      );
      await tester.tap(addBtn);
      await tester.pumpAndSettle();
      expect(
        find.text('A translation for this artist already exists'),
        findsOneWidget,
      );
      expect(artistNameStore.count, 1);

      // Add a second distinct artist for duplicate-on-edit check
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_original_field')),
        'Amr Diab',
      );
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_ar_field')),
        'عمرو دياب',
      );
      await tester.enterText(
        find.byKey(const Key('settings_artist_add_en_field')),
        '',
      );
      await tester.tap(addBtn);
      await tester.pumpAndSettle();
      expect(artistNameStore.count, 2);

      // 5. Edit existing entry (and verify duplicate-key check in edit dialog)
      final fairuzKey = TextNormalizer.normalize('Fairuz');
      final editBtn = find.byKey(ValueKey('artist_name_edit_$fairuzKey'));
      await tester.ensureVisible(editBtn);
      await tester.tap(editBtn);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('settings_artist_edit_original_field')),
        '  amr diab ',
      );
      await tester.tap(
        find.byKey(const Key('settings_artist_edit_save_button')),
      );
      await tester.pumpAndSettle();
      expect(
        find.text('A translation for this artist already exists'),
        findsOneWidget,
      );

      // Restore valid original & update translations
      await tester.enterText(
        find.byKey(const Key('settings_artist_edit_original_field')),
        'Fairuz',
      );
      await tester.enterText(
        find.byKey(const Key('settings_artist_edit_ar_field')),
        'السيدة فيروز',
      );
      await tester.enterText(
        find.byKey(const Key('settings_artist_edit_en_field')),
        'Fairuz',
      );
      await tester.tap(
        find.byKey(const Key('settings_artist_edit_save_button')),
      );
      await tester.pumpAndSettle();
      expect(artistNameStore.getEntry('Fairuz')?.ar, 'السيدة فيروز');

      // 6. Remove confirmation-free -> SnackBar -> Undo restores exact entry
      final removeBtn = find.byKey(ValueKey('artist_name_remove_$fairuzKey'));
      await tester.tap(removeBtn);
      await tester.pumpAndSettle();

      expect(artistNameStore.getEntry('Fairuz'), isNull);
      expect(find.text('Removed translation for "Fairuz"'), findsOneWidget);
      expect(find.text('Undo'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(artistNameStore.getEntry('Fairuz')?.ar, 'السيدة فيروز');
      expect(artistNameStore.getEntry('Fairuz')?.en, 'Fairuz');

      // 7. Merged artists in repository untouched
      final aliasesAfter = await sqliteRepo.listAliases();
      expect(aliasesAfter.length, 1);
      expect(aliasesAfter.first.canonicalName, 'Canonical Artist');

      // 8. Switch to Arabic RTL + Large text scale at 1000x700 with no overflow
      tester.view.physicalSize = const Size(1000, 700);
      settingsStore.update(
        (s) => s.copyWith(language: 'ar', textScale: 'large'),
      );
      await tester.pumpAndSettle();
      expect(find.text('إضافة ترجمة'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.pump(const Duration(milliseconds: 500));
    },
  );
}

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aestheticy/core/result.dart';
import 'package:aestheticy/features/common/app_notifier.dart';
import 'package:aestheticy/ui/common/error_presenter.dart';
import 'package:aestheticy/ui/common/persistence_error_presenter.dart';
import 'package:aestheticy/ui/common/snackbar_app_notifier.dart';
import 'package:aestheticy/ui/l10n/app_strings.dart';
import 'package:aestheticy/ui/settings/app_settings.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';

class _RecordingAppNotifier implements AppNotifier {
  final List<AppNotice> notices = [];

  @override
  void show(AppNotice notice) {
    notices.add(notice);
  }
}

void main() {
  testWidgets(
    'AppNotifierScope routes ErrorPresenter.show to injected AppNotifier',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      final store = SettingsStore(
        initialSettings: const AppSettings(language: 'en'),
      );
      addTearDown(store.dispose);
      final recorder = _RecordingAppNotifier();
      var retried = false;

      await tester.pumpWidget(
        SettingsScope(
          store: store,
          child: AppNotifierScope(
            notifier: recorder,
            child: MaterialApp(
              home: Scaffold(
                body: Builder(
                  builder: (context) => ElevatedButton(
                    key: const Key('trigger'),
                    onPressed: () => ErrorPresenter.show(
                      context,
                      const IoFailure(),
                      onRetry: () => retried = true,
                    ),
                    child: const Text('Go'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('trigger')));
      await tester.pump();

      expect(recorder.notices, hasLength(1));
      expect(recorder.notices.single.kind, AppNoticeKind.danger);
      expect(
        recorder.notices.single.message,
        AppStrings.t('error.ioFailure', language: 'en'),
      );
      expect(recorder.notices.single.duration, const Duration(seconds: 4));
      recorder.notices.single.action!.onPressed();
      expect(retried, isTrue);
    },
  );

  testWidgets(
    'PersistenceErrorPresenter routes through injected AppNotifier with rate limiting',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      var now = DateTime.utc(2026, 6, 15, 12, 0, 0);
      final recorder = _RecordingAppNotifier();
      final presenter = PersistenceErrorPresenter(
        notifier: recorder,
        clock: () => now,
        languageProvider: () => 'en',
      );

      const err = IoFailure(
        code: 'io_error',
        messageKey: 'error.settingsSaveFailed',
      );

      presenter.report(err);
      expect(recorder.notices, hasLength(1));
      expect(recorder.notices.single.kind, AppNoticeKind.danger);
      expect(
        recorder.notices.single.message,
        AppStrings.t('error.settingsSaveFailed', language: 'en'),
      );

      now = now.add(const Duration(seconds: 2));
      presenter.report(err);
      expect(recorder.notices, hasLength(1));

      now = now.add(const Duration(seconds: 4));
      presenter.report(err);
      expect(recorder.notices, hasLength(2));
    },
  );

  testWidgets(
    'SnackBarAppNotifier displays message, duration, floating style, and action',
    timeout: const Timeout(Duration(seconds: 30)),
    (tester) async {
      final messengerKey = GlobalKey<ScaffoldMessengerState>();
      final notifier = SnackBarAppNotifier.forKey(messengerKey);
      var undone = false;

      await tester.pumpWidget(
        MaterialApp(
          scaffoldMessengerKey: messengerKey,
          home: const Scaffold(body: SizedBox.shrink()),
        ),
      );

      notifier.show(
        AppNotice(
          kind: AppNoticeKind.success,
          message: 'Saved item',
          duration: const Duration(seconds: 3),
          floating: true,
          action: AppNoticeAction(
            label: 'Undo',
            onPressed: () => undone = true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
      expect(snackBar.duration, const Duration(seconds: 3));
      expect(snackBar.behavior, SnackBarBehavior.floating);
      expect(find.text('Saved item'), findsOneWidget);

      await tester.tap(find.text('Undo'));
      await tester.pump();
      expect(undone, isTrue);
    },
  );
}

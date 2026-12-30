/// Central rate-limited presenter for persistence and user-data [AppError]s.
library;

import 'package:flutter/material.dart';

import '../../core/result.dart';
import '../../features/common/app_notifier.dart';
import '../../library/user_data_access_mode.dart';
import '../l10n/app_strings.dart';
import 'error_presenter.dart';
import 'snackbar_app_notifier.dart';

/// Surfaces store and user-collection persistence failures via [AppNotifier]
/// (defaulting to the root [ScaffoldMessengerState]) with per-key rate limiting
/// and Safe Read-Only deduplication.
class PersistenceErrorPresenter {
  /// Default minimum interval between SnackBars for the same error key.
  static const Duration defaultRateLimit = Duration(seconds: 5);

  /// Root messenger key attached to the application's [MaterialApp].
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey;

  /// Optional injected notifier; defaults to a [SnackBarAppNotifier] bound to
  /// [scaffoldMessengerKey].
  final AppNotifier? notifier;

  /// Minimum interval between consecutive SnackBars for the same error key.
  final Duration rateLimit;

  /// Injectable clock for deterministic rate-limit testing.
  final DateTime Function() clock;

  /// Active UI language code provider (`'en'` or `'ar'`).
  String Function()? languageProvider;

  /// Optional callback to open the logs folder from the SnackBar action.
  VoidCallback? onOpenLog;

  final Map<String, DateTime> _lastShownByKey = {};
  late final AppNotifier _effectiveNotifier;

  /// Creates a [PersistenceErrorPresenter].
  PersistenceErrorPresenter({
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
    this.notifier,
    this.rateLimit = defaultRateLimit,
    DateTime Function()? clock,
    this.languageProvider,
    this.onOpenLog,
  })  : scaffoldMessengerKey =
            scaffoldMessengerKey ?? GlobalKey<ScaffoldMessengerState>(),
        clock = clock ?? DateTime.now {
    _effectiveNotifier =
        notifier ?? SnackBarAppNotifier.forKey(this.scaffoldMessengerKey);
  }

  /// Returns `true` if [error] represents a Safe Read-Only block that is
  /// already handled by the dedicated read-only notice.
  static bool isReadOnlyError(AppError error) {
    return error.code == 'userdata_read_only' ||
        error.cause is UserDataReadOnlyException;
  }

  /// Attaches live UI dependencies once the root widget mounts.
  void attach({
    required String Function() languageProvider,
    VoidCallback? onOpenLog,
  }) {
    this.languageProvider = languageProvider;
    this.onOpenLog = onOpenLog;
  }

  bool _allowEmit(String key) {
    final now = clock();
    final previous = _lastShownByKey[key];
    if (previous != null && now.difference(previous) < rateLimit) {
      return false;
    }
    _lastShownByKey[key] = now;
    return true;
  }

  /// Reports [error] through [_effectiveNotifier], respecting Safe Read-Only
  /// deduplication and per-key rate limiting.
  void report(AppError error) {
    if (isReadOnlyError(error)) return;
    if (notifier == null && scaffoldMessengerKey.currentState == null) return;
    if (!_allowEmit(error.messageKey)) return;

    final lang = languageProvider?.call() ?? 'en';
    final message = AppStrings.t(
      error.messageKey,
      language: lang,
      args: error.messageArgs,
    );
    final openLog = onOpenLog;
    _effectiveNotifier.show(
      AppNotice(
        kind: AppNoticeKind.danger,
        message: message,
        duration: const Duration(seconds: 4),
        maxLines: 2,
        action: openLog != null
            ? AppNoticeAction(
                label: AppStrings.t('error.actionOpenLog', language: lang),
                onPressed: openLog,
              )
            : null,
      ),
    );
  }

  /// Reports [error] using a local [BuildContext] via [ErrorPresenter.show],
  /// still applying Safe Read-Only deduplication and per-key rate limiting.
  void reportInContext(BuildContext context, AppError error) {
    if (isReadOnlyError(error)) return;
    if (!context.mounted) return;
    if (!_allowEmit(error.messageKey)) return;
    ErrorPresenter.show(
      context,
      error,
      onOpenLog: onOpenLog,
      notifier: notifier,
    );
  }
}

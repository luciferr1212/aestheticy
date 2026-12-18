/// Central rate-limited presenter for persistence and user-data [AppError]s.
library;

import 'package:flutter/material.dart';

import '../../core/result.dart';
import '../../library/user_data_access_mode.dart';
import '../l10n/app_strings.dart';
import 'error_presenter.dart';

/// Surfaces store and user-collection persistence failures via the root
/// [ScaffoldMessengerState] with per-key rate limiting and Safe Read-Only
/// deduplication.
class PersistenceErrorPresenter {
  /// Default minimum interval between SnackBars for the same error key.
  static const Duration defaultRateLimit = Duration(seconds: 5);

  /// Root messenger key attached to the application's [MaterialApp].
  final GlobalKey<ScaffoldMessengerState> scaffoldMessengerKey;

  /// Minimum interval between consecutive SnackBars for the same error key.
  final Duration rateLimit;

  /// Injectable clock for deterministic rate-limit testing.
  final DateTime Function() clock;

  /// Active UI language code provider (`'en'` or `'ar'`).
  String Function()? languageProvider;

  /// Optional callback to open the logs folder from the SnackBar action.
  VoidCallback? onOpenLog;

  final Map<String, DateTime> _lastShownByKey = {};

  /// Creates a [PersistenceErrorPresenter].
  PersistenceErrorPresenter({
    GlobalKey<ScaffoldMessengerState>? scaffoldMessengerKey,
    this.rateLimit = defaultRateLimit,
    DateTime Function()? clock,
    this.languageProvider,
    this.onOpenLog,
  })  : scaffoldMessengerKey =
            scaffoldMessengerKey ?? GlobalKey<ScaffoldMessengerState>(),
        clock = clock ?? DateTime.now;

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

  /// Reports [error] through the root [ScaffoldMessengerState], respecting
  /// Safe Read-Only deduplication and per-key rate limiting.
  void report(AppError error) {
    if (isReadOnlyError(error)) return;
    final messenger = scaffoldMessengerKey.currentState;
    if (messenger == null) return;
    if (!_allowEmit(error.messageKey)) return;

    final lang = languageProvider?.call() ?? 'en';
    final message = AppStrings.t(
      error.messageKey,
      language: lang,
      args: error.messageArgs,
    );
    final openLog = onOpenLog;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          message,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        duration: const Duration(seconds: 4),
        action: openLog != null
            ? SnackBarAction(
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
    ErrorPresenter.show(context, error, onOpenLog: onOpenLog);
  }
}

/// Localized SnackBar/banner presentation helper for structured [AppError]s.
library;

import 'package:flutter/material.dart';

import '../../core/result.dart';
import '../../features/common/app_notifier.dart';
import '../l10n/app_strings.dart';
import 'snackbar_app_notifier.dart';

/// Maps [AppError] instances to concise localized UI feedback.
abstract final class ErrorPresenter {
  /// Returns the localized one-line message for [error] using [context].
  static String messageFor(BuildContext context, AppError error) {
    return context.t(error.messageKey, args: error.messageArgs);
  }

  /// Displays a calm single-line notice for [error] when [context] is mounted.
  ///
  /// Routes through [notifier], the nearest [AppNotifierScope], or a
  /// [SnackBarAppNotifier] backed by [ScaffoldMessenger].
  /// When [onRetry] is provided, attaches a Retry action; otherwise attaches an
  /// Open Logs action when [onOpenLog] is provided.
  static void show(
    BuildContext context,
    AppError error, {
    VoidCallback? onRetry,
    VoidCallback? onOpenLog,
    Duration duration = const Duration(seconds: 4),
    AppNotifier? notifier,
  }) {
    if (!context.mounted) return;
    final resolvedNotifier = notifier ??
        AppNotifierScope.maybeOf(context) ??
        SnackBarAppNotifier.maybeOf(context);
    if (resolvedNotifier == null) return;

    final AppNoticeAction? action;
    if (onRetry != null) {
      action = AppNoticeAction(
        label: context.t('error.actionRetry'),
        onPressed: onRetry,
      );
    } else if (onOpenLog != null) {
      action = AppNoticeAction(
        label: context.t('error.actionOpenLog'),
        onPressed: onOpenLog,
      );
    } else {
      action = null;
    }

    resolvedNotifier.show(
      AppNotice(
        kind: AppNoticeKind.danger,
        message: messageFor(context, error),
        duration: duration,
        action: action,
        maxLines: 2,
      ),
    );
  }
}

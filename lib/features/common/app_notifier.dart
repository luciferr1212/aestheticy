/// UI-agnostic notification contract for transient user feedback.
library;

import 'package:flutter/foundation.dart';

/// Semantic severity of an [AppNotice].
enum AppNoticeKind {
  /// Neutral informational notice.
  info,

  /// Confirmation that an operation succeeded.
  success,

  /// Non-fatal caution or refusal notice.
  warning,

  /// Error or failure notice.
  danger,
}

/// Optional action button attached to an [AppNotice].
class AppNoticeAction {
  /// Already localized action label.
  final String label;

  /// Callback invoked when the user activates the action.
  final VoidCallback onPressed;

  /// Creates an [AppNoticeAction].
  const AppNoticeAction({
    required this.label,
    required this.onPressed,
  });
}

/// Transient user-facing notice emitted through an [AppNotifier].
class AppNotice {
  /// Severity classification of the notice.
  final AppNoticeKind kind;

  /// Already localized message text.
  final String message;

  /// Optional action button (for example Retry, Undo, or Open folder).
  final AppNoticeAction? action;

  /// Optional display duration override.
  final Duration? duration;

  /// Whether the notice should use floating presentation style when supported.
  final bool floating;

  /// Optional maximum line count before ellipsis truncation.
  final int? maxLines;

  /// Creates an [AppNotice].
  const AppNotice({
    required this.kind,
    required this.message,
    this.action,
    this.duration,
    this.floating = false,
    this.maxLines,
  });
}

/// Abstraction for presenting transient [AppNotice] messages without coupling
/// callers to `ScaffoldMessenger` or a specific UI shell.
abstract class AppNotifier {
  /// Presents [notice] to the user.
  void show(AppNotice notice);
}

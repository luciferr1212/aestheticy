/// Material [SnackBar]-backed [AppNotifier] and [InheritedWidget] scope.
library;

import 'package:flutter/material.dart';

import '../../features/common/app_notifier.dart';

/// Reproduces today's Material [SnackBar] presentation behaviour through
/// [ScaffoldMessenger] while implementing the UI-agnostic [AppNotifier] contract.
class SnackBarAppNotifier implements AppNotifier {
  /// Default duration used when [AppNotice.duration] is omitted.
  static const Duration defaultDuration = Duration(seconds: 4);

  final ScaffoldMessengerState? Function() _messengerProvider;

  /// Creates a [SnackBarAppNotifier] bound directly to [messenger].
  SnackBarAppNotifier(ScaffoldMessengerState messenger)
      : _messengerProvider = (() => messenger);

  /// Creates a [SnackBarAppNotifier] that resolves [key.currentState] on demand.
  SnackBarAppNotifier.forKey(GlobalKey<ScaffoldMessengerState> key)
      : _messengerProvider = (() => key.currentState);

  /// Returns a [SnackBarAppNotifier] backed by the nearest [ScaffoldMessenger],
  /// or `null` when none exists above [context].
  static SnackBarAppNotifier? maybeOf(BuildContext context) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return null;
    return SnackBarAppNotifier(messenger);
  }

  @override
  void show(AppNotice notice) {
    final messenger = _messengerProvider();
    if (messenger == null) return;
    final action = notice.action;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          notice.message,
          maxLines: notice.maxLines,
          overflow: notice.maxLines != null ? TextOverflow.ellipsis : null,
        ),
        duration: notice.duration ?? defaultDuration,
        behavior: notice.floating ? SnackBarBehavior.floating : null,
        action: action != null
            ? SnackBarAction(
                label: action.label,
                onPressed: action.onPressed,
              )
            : null,
      ),
    );
  }
}

/// Provides the active [AppNotifier] to descendant widgets without coupling
/// callers to [SnackBarAppNotifier] or `ScaffoldMessenger`.
class AppNotifierScope extends InheritedWidget {
  /// Active notifier instance for this subtree.
  final AppNotifier notifier;

  /// Creates an [AppNotifierScope].
  const AppNotifierScope({
    super.key,
    required this.notifier,
    required super.child,
  });

  /// Returns the nearest [AppNotifier] above [context], or `null` if absent.
  ///
  /// Uses [BuildContext.getInheritedWidgetOfExactType] so it is safe to call
  /// from event handlers and async callbacks outside `build`.
  static AppNotifier? maybeOf(BuildContext context) {
    return context
        .getInheritedWidgetOfExactType<AppNotifierScope>()
        ?.notifier;
  }

  /// Returns the nearest [AppNotifier] above [context].
  static AppNotifier of(BuildContext context) {
    final notifier = maybeOf(context);
    assert(notifier != null, 'No AppNotifierScope found in context.');
    return notifier!;
  }

  @override
  bool updateShouldNotify(AppNotifierScope oldWidget) {
    return notifier != oldWidget.notifier;
  }
}

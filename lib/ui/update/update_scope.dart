import 'package:flutter/widgets.dart';

import 'package:aestheticy/features/update/update_service.dart';

/// Provides [UpdateService] down the widget tree so Settings and AppShell
/// reactively reflect update state without importing platform services.
class UpdateScope extends InheritedNotifier<UpdateService> {
  const UpdateScope({
    super.key,
    required UpdateService service,
    required super.child,
  }) : super(notifier: service);

  /// Subscribes the caller to [UpdateService] updates, or returns `null` when
  /// no [UpdateScope] exists in the tree.
  static UpdateService? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<UpdateScope>()?.notifier;
  }
}

import 'package:flutter/widgets.dart';

import 'package:aestheticy/library/folder_availability_service.dart';

/// Provides [FolderAvailabilityService] down the widget tree so track lists
/// and library health views reactively reflect unavailable/review folders.
class FolderAvailabilityScope
    extends InheritedNotifier<FolderAvailabilityService> {
  const FolderAvailabilityScope({
    super.key,
    required FolderAvailabilityService service,
    required super.child,
  }) : super(notifier: service);

  /// Subscribes the caller to folder availability updates, or returns `null`
  /// when no [FolderAvailabilityScope] exists in the tree.
  static FolderAvailabilityService? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<FolderAvailabilityScope>()
        ?.notifier;
  }
}

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Explicit opt-in scope mounted by the standalone `lib/main_v2_gallery.dart`
/// entry point so UI v2 gallery widgets render in release builds without
/// exposing them from `lib/main.dart` or `AestheticyApp`.
///
/// Outside a [V2GalleryHost], gallery widgets render only when [kDebugMode] is
/// `true` (preserving standalone widget tests and debug previews).
class V2GalleryHost extends InheritedWidget {
  /// Creates a [V2GalleryHost].
  const V2GalleryHost({
    super.key,
    required super.child,
  });

  /// Returns `true` when [context] is nested inside a [V2GalleryHost].
  static bool hasHost(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<V2GalleryHost>() != null;
  }

  /// Returns `true` when a gallery widget is permitted to render in [context]:
  /// either inside a [V2GalleryHost] (standalone gallery entry point, including
  /// release builds) or in [kDebugMode] (debug runs and widget tests).
  static bool isAllowed(
    BuildContext context, {
    @visibleForTesting bool? debugModeOverride,
  }) {
    if (debugModeOverride ?? kDebugMode) {
      return true;
    }
    return hasHost(context);
  }

  @override
  bool updateShouldNotify(covariant V2GalleryHost oldWidget) => false;
}

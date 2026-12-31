/// UI v2 [AppNotifier] adapter backed by [ToastController].
///
/// Not wired into the live app shell yet; existing SnackBar notifications
/// continue to run through `SnackBarAppNotifier` until cutover.
library;

import '../../features/common/app_notifier.dart';
import 'v2_toast.dart';

/// Forwards [AppNotice] calls to a [ToastController].
class ToastAppNotifier implements AppNotifier {
  /// Target toast queue controller.
  final ToastController controller;

  /// Creates a [ToastAppNotifier] forwarding notices to [controller].
  const ToastAppNotifier(this.controller);

  @override
  void show(AppNotice notice) {
    final kind = switch (notice.kind) {
      AppNoticeKind.info => V2ToastKind.info,
      AppNoticeKind.success => V2ToastKind.success,
      AppNoticeKind.warning => V2ToastKind.warning,
      AppNoticeKind.danger => V2ToastKind.danger,
    };

    final action = notice.action;
    controller.show(
      kind: kind,
      title: notice.message,
      duration: notice.duration,
      undoAction: action != null
          ? V2ToastAction(
              label: action.label,
              onPressed: action.onPressed,
            )
          : null,
    );
  }
}

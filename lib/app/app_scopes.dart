import 'package:flutter/widgets.dart';

import 'package:aestheticy/audio/audio_engine.dart';
import 'package:aestheticy/features/collections/user_collections.dart';
import 'package:aestheticy/features/common/app_notifier.dart';
import 'package:aestheticy/features/update/update_service.dart';
import 'package:aestheticy/library/folder_availability_service.dart';
import 'package:aestheticy/ui/artist_names/artist_name_scope.dart';
import 'package:aestheticy/ui/artist_names/artist_name_store.dart';
import 'package:aestheticy/ui/audio_panels/eq_controller.dart';
import 'package:aestheticy/ui/audio_panels/eq_scope.dart';
import 'package:aestheticy/ui/common/snackbar_app_notifier.dart';
import 'package:aestheticy/ui/library/folder_availability_scope.dart';
import 'package:aestheticy/ui/settings/settings_scope.dart';
import 'package:aestheticy/ui/settings/settings_store.dart';
import 'package:aestheticy/ui/shell/volume_hud.dart';
import 'package:aestheticy/ui/update/update_scope.dart';

/// Groups the root [InheritedNotifier] scopes and [VolumeHudOverlay] mounted
/// inside [MaterialApp.builder].
class AppScopes extends StatelessWidget {
  final SettingsStore settingsStore;
  final VolumeHudController volumeHudController;
  final ArtistNameStore artistNameStore;
  final EqController eqController;
  final UserCollections userCollections;
  final FolderAvailabilityService folderAvailabilityService;
  final UpdateService? updateService;
  final AppNotifier? appNotifier;
  final AudioEngine engine;
  final Widget child;

  /// Creates an [AppScopes].
  const AppScopes({
    super.key,
    required this.settingsStore,
    required this.volumeHudController,
    required this.artistNameStore,
    required this.eqController,
    required this.userCollections,
    required this.folderAvailabilityService,
    required this.engine,
    required this.child,
    this.updateService,
    this.appNotifier,
  });

  @override
  Widget build(BuildContext context) {
    Widget content = VolumeHudOverlay(
      controller: volumeHudController,
      engine: engine,
      settingsStore: settingsStore,
      child: child,
    );

    if (updateService != null) {
      content = UpdateScope(
        service: updateService!,
        child: content,
      );
    }

    if (appNotifier != null) {
      content = AppNotifierScope(
        notifier: appNotifier!,
        child: content,
      );
    }

    return SettingsScope(
      store: settingsStore,
      child: VolumeHudScope(
        controller: volumeHudController,
        child: ArtistNameScope(
          store: artistNameStore,
          child: EqScope(
            controller: eqController,
            child: UserCollectionsScope(
              collections: userCollections,
              child: FolderAvailabilityScope(
                service: folderAvailabilityService,
                child: content,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Tracks open [PopupRoute] depth on the root [Navigator] so global desktop
/// shortcuts do not fire while modal dialogs or sheets are active.
class AppModalRouteObserver extends NavigatorObserver {
  int _popupDepth = 0;

  /// Whether at least one [PopupRoute] is currently pushed.
  bool get hasPopupRoute => _popupDepth > 0;

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) _popupDepth++;
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute && _popupDepth > 0) _popupDepth--;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute && _popupDepth > 0) _popupDepth--;
  }
}

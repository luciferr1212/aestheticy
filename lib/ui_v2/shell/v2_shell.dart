import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../features/shell/shell_controller.dart';
import '../../features/shell/shell_destination.dart';
import '../../ui/l10n/app_strings.dart';
import '../components/v2_surface.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_sidebar.dart';

/// Width below which [V2Shell] forces the sidebar into compact icon-only mode
/// without mutating the user's persisted `sidebarCompact` preference.
///
/// Sourced from `stage6-02-shell-and-home-spec.md` (the legacy `AppShell` did
/// not auto-collapse the sidebar by width).
const double kV2ShellForceCompactWidth = 1180.0;

/// Width below which the docked side panel renders as an overlay instead of
/// taking inline horizontal space alongside main content.
///
/// Sourced from `stage6-02-shell-and-home-spec.md`.
const double kV2ShellOverlayPanelWidth = 1280.0;

/// Height of the bottom ground fade layer sitting under the floating player
/// bar and above scrolling content (`Home.dc.html`, `RTL.dc.html`).
const double kV2ShellFloorFadeHeight = 56.0;

/// Top padding inside the main content region (`Home.dc.html`: `padding-top: 20px`).
const double kV2ShellContentTopPadding = V2Space.s5;

/// Minimum recommended desktop window dimensions from design tokens.
const Size kV2ShellWindowMinSize = Size(
  V2Layout.windowMinWidth,
  V2Layout.windowMinHeight,
);

/// Controller-driven UI v2 desktop application shell.
///
/// Hosts fixed layout slots for the title bar (`44 px`), matte sidebar
/// (`240 px` expanded / `72 px` compact), main content area, optional docked
/// side panel (`360 px`), and floating player bar (`84 px`) with RTL mirroring
/// via `Directionality` and deterministic `sidebar -> content` keyboard focus
/// order.
class V2Shell extends StatelessWidget {
  /// Navigation, sidebar compact, side-panel, and search state controller.
  final ShellController controller;

  /// Optional title bar widget for the `44 px` top slot.
  /// Renders a matte token placeholder when omitted.
  final Widget? titleBar;

  /// Optional player bar widget for the `84 px` bottom floating slot.
  /// Renders a matte token placeholder when omitted.
  final Widget? playerBar;

  /// Optional docked side-panel widget for the `360 px` end slot.
  /// Renders a matte token placeholder when omitted and the panel is open.
  final Widget? sidePanel;

  /// Per-destination content builders. Destinations without an entry fall back
  /// to [defaultDestinationBuilder] or a titled placeholder box.
  final Map<ShellDestination, WidgetBuilder>? destinationBuilders;

  /// Optional fallback content builder when [destinationBuilders] has no entry
  /// for [ShellController.current].
  final WidgetBuilder? defaultDestinationBuilder;

  /// Optional callback invoked when the Folders sidebar item is activated.
  final VoidCallback? onOpenFolders;

  /// Optional per-destination count badges displayed in the expanded sidebar.
  final Map<ShellDestination, int>? sidebarItemCounts;

  /// Whether to hide the title bar slot and reserve `0` height for it
  /// (e.g. while in fullscreen mode).
  final bool hideTitleBar;

  /// Optional reactive fullscreen flag (e.g. `WindowChrome.isFullScreen`)
  /// that hides the title bar slot and collapses its reserved height to `0`.
  final ValueListenable<bool>? isFullScreen;

  /// Creates a [V2Shell].
  const V2Shell({
    super.key,
    required this.controller,
    this.titleBar,
    this.playerBar,
    this.sidePanel,
    this.destinationBuilders,
    this.defaultDestinationBuilder,
    this.onOpenFolders,
    this.sidebarItemCounts,
    this.hideTitleBar = false,
    this.isFullScreen,
  });

  /// Resolves the localized display label for [destination] using `AppStrings`.
  static String labelForDestination(
    BuildContext context,
    ShellDestination destination,
  ) {
    return switch (destination) {
      ShellDestination.home => context.t('nav.home'),
      ShellDestination.albums => context.t('nav.albums'),
      ShellDestination.artists => context.t('nav.artists'),
      ShellDestination.tracks => context.t('nav.tracks'),
      ShellDestination.stats => context.t('nav.stats'),
      ShellDestination.wrapped => context.t('shell.destination.wrapped'),
      ShellDestination.albumDetail =>
        context.t('shell.destination.albumDetail'),
      ShellDestination.artistDetail =>
        context.t('shell.destination.artistDetail'),
      ShellDestination.audioLab => context.t('nav.audioLab'),
      ShellDestination.folders => context.t('nav.folders'),
      ShellDestination.nowPlaying => context.t('shell.destination.nowPlaying'),
      ShellDestination.fullScreen => context.t('shell.destination.fullScreen'),
      ShellDestination.settings => context.t('nav.settings'),
      ShellDestination.audioPanels =>
        context.t('shell.destination.audioPanels'),
      ShellDestination.playlists => context.t('nav.playlists'),
      ShellDestination.playlistDetail =>
        context.t('shell.destination.playlistDetail'),
      ShellDestination.smartPlaylistDetail =>
        context.t('shell.destination.smartPlaylistDetail'),
      ShellDestination.favorites => context.t('nav.favorites'),
      ShellDestination.recentlyPlayed => context.t('nav.recent'),
      ShellDestination.lyrics => context.t('lyrics.title'),
      ShellDestination.queue => context.t('queue.title'),
    };
  }

  /// Resolves the localized display label for a [ShellSidePanelTab].
  static String labelForSidePanelTab(
    BuildContext context,
    ShellSidePanelTab tab,
  ) {
    return switch (tab) {
      ShellSidePanelTab.queue => context.t('queue.title'),
      ShellSidePanelTab.lyrics => context.t('lyrics.title'),
      ShellSidePanelTab.eq => context.t('shell.eqTab'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    const bottomChromeInset =
        V2Layout.gutter + V2Layout.playerBarHeight + V2Layout.gutter;

    final Listenable shellListenable = isFullScreen != null
        ? Listenable.merge([controller, isFullScreen!])
        : controller;

    return ColoredBox(
      color: tokens.ground,
      child: ListenableBuilder(
        listenable: shellListenable,
        builder: (context, _) {
          return LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              final effectiveTitleBarHidden = hideTitleBar ||
                  (isFullScreen?.value ?? false) ||
                  controller.current == ShellDestination.fullScreen;
              final effectiveContentTop = effectiveTitleBarHidden
                  ? V2Layout.gutter
                  : V2Layout.contentTop;
              final forcedCompact = maxWidth < kV2ShellForceCompactWidth;
              final effectiveCompact =
                  forcedCompact || controller.sidebarCompact;

              final showSidePanel = controller.sidePanelOpen &&
                  controller.canShowSidePanelForDestination;
              final overlaySidePanel =
                  showSidePanel && maxWidth < kV2ShellOverlayPanelWidth;
              final dockedSidePanel = showSidePanel && !overlaySidePanel;

              final current = controller.current;
              final builder = destinationBuilders?[current] ??
                  defaultDestinationBuilder;
              final Widget contentChild = builder != null
                  ? builder(context)
                  : _V2ShellPlaceholder(
                      key: Key('v2_shell_destination_placeholder_${current.name}'),
                      label: labelForDestination(context, current),
                      borderRadius: V2Radius.md,
                    );

              final Widget effectiveSidePanel = sidePanel ??
                  _V2ShellPlaceholder(
                    key: const Key('v2_shell_side_panel_placeholder'),
                    label:
                        '${context.t('shell.sidePanelPlaceholder')} · ${labelForSidePanelTab(context, controller.sidePanelTab)}',
                    borderRadius: V2Layout.sidebarCollapsedPanelRadius,
                  );

              final overlayPanelWidth = math.min(
                V2Layout.dockedPanelWidth,
                math.max(0.0, maxWidth - V2Layout.gutter * 2),
              );

              return FocusTraversalGroup(
                policy: OrderedTraversalPolicy(),
                child: Stack(
                  children: [
                    // 1. Title bar slot (44 px fixed; 0 height when hidden in full screen)
                    if (!effectiveTitleBarHidden)
                      PositionedDirectional(
                        top: 0,
                        start: 0,
                        end: 0,
                        height: V2Layout.titleBarHeight,
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(0),
                          child: KeyedSubtree(
                            key: const Key('v2_shell_title_bar_slot'),
                            child: titleBar ??
                                _V2ShellPlaceholder(
                                  key: const Key('v2_shell_title_bar_placeholder'),
                                  label: context.t('shell.titleBarPlaceholder'),
                                  borderRadius: 0.0,
                                ),
                          ),
                        ),
                      ),

                    // 2. Main structural row: Sidebar -> Content -> optional Docked Panel
                    PositionedDirectional(
                      top: effectiveContentTop,
                      start: V2Layout.gutter,
                      end: V2Layout.gutter,
                      bottom: 0,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FocusTraversalOrder(
                            order: const NumericFocusOrder(1),
                            child: Padding(
                              padding: const EdgeInsetsDirectional.only(
                                bottom: bottomChromeInset,
                              ),
                              child: V2Sidebar(
                                currentDestination: current,
                                isCompact: effectiveCompact,
                                onSelectDestination: controller.navigateTo,
                                onToggleCompact:
                                    controller.toggleSidebarCompact,
                                onOpenFolders: onOpenFolders,
                                itemCounts: sidebarItemCounts,
                              ),
                            ),
                          ),
                          const SizedBox(width: V2Layout.gutter),
                          Expanded(
                            child: FocusTraversalOrder(
                              order: const NumericFocusOrder(2),
                              child: KeyedSubtree(
                                key: const Key('v2_shell_content_slot'),
                                child: Padding(
                                  padding: const EdgeInsetsDirectional.only(
                                    top: kV2ShellContentTopPadding,
                                    bottom: bottomChromeInset,
                                  ),
                                  child: ClipRect(child: contentChild),
                                ),
                              ),
                            ),
                          ),
                          if (dockedSidePanel) ...[
                            const SizedBox(width: V2Layout.gutter),
                            FocusTraversalOrder(
                              order: const NumericFocusOrder(3),
                              child: Padding(
                                padding: const EdgeInsetsDirectional.only(
                                  bottom: bottomChromeInset,
                                ),
                                child: SizedBox(
                                  key: const Key('v2_shell_side_panel_slot'),
                                  width: V2Layout.dockedPanelWidth,
                                  child: effectiveSidePanel,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),

                    // 3. Floor fade under player bar, above scrolling content
                    PositionedDirectional(
                      start: 0,
                      end: 0,
                      bottom: 0,
                      height: kV2ShellFloorFadeHeight,
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.bottomCenter,
                              end: Alignment.topCenter,
                              colors: [
                                tokens.ground,
                                tokens.ground,
                                tokens.ground.withValues(alpha: 0.0),
                              ],
                              stops: const [
                                0.0,
                                V2Layout.gutter / kV2ShellFloorFadeHeight,
                                1.0,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                    // 4. Overlay side panel on narrower windows (< 1280 px)
                    if (overlaySidePanel)
                      PositionedDirectional(
                        top: effectiveContentTop,
                        end: V2Layout.gutter,
                        bottom: bottomChromeInset,
                        width: overlayPanelWidth,
                        child: FocusTraversalOrder(
                          order: const NumericFocusOrder(3),
                          child: KeyedSubtree(
                            key: const Key('v2_shell_side_panel_slot'),
                            child: effectiveSidePanel,
                          ),
                        ),
                      ),

                    // 5. Floating player bar slot (84 px fixed)
                    PositionedDirectional(
                      start: V2Layout.gutter,
                      end: V2Layout.gutter,
                      bottom: V2Layout.gutter,
                      height: V2Layout.playerBarHeight,
                      child: FocusTraversalOrder(
                        order: const NumericFocusOrder(4),
                        child: KeyedSubtree(
                          key: const Key('v2_shell_player_bar_slot'),
                          child: playerBar ??
                              _V2ShellPlaceholder(
                                key: const Key('v2_shell_player_bar_placeholder'),
                                label: context.t('shell.playerBarPlaceholder'),
                                borderRadius:
                                    V2Layout.sidebarCollapsedPanelRadius,
                              ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _V2ShellPlaceholder extends StatelessWidget {
  final String label;
  final double borderRadius;

  const _V2ShellPlaceholder({
    super.key,
    required this.label,
    required this.borderRadius,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return V2Surface(
      kind: V2SurfaceKind.matte,
      elevation: V2SurfaceElevation.e1,
      borderRadius: borderRadius,
      backgroundColor: tokens.surface1,
      borderColor: tokens.borderSubtle,
      borderWidth: 1.0,
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.titleS.copyWith(
            color: tokens.textSecondary,
          ),
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';

import '../../features/shell/shell_controller.dart';
import '../../features/shell/shell_destination.dart';
import '../../features/side_panel/eq_panel_controller.dart';
import '../../features/side_panel/lyrics_panel_controller.dart';
import '../../features/side_panel/queue_panel_controller.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../components/v2_button.dart';
import '../components/v2_inputs.dart';
import '../components/v2_surface.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_eq_panel_tab.dart';
import 'v2_lyrics_panel_tab.dart';
import 'v2_queue_panel_tab.dart';

/// Window width threshold below which [V2SidePanel] opens in overlay (glass)
/// mode instead of docked (matte) mode (`stage6-04` §4).
const double kV2SidePanelOverlayBreakpoint = 1280.0;

/// UI v2 docked/overlay right side panel (`RightPanel.dc.html`,
/// `PanelStates.dc.html`, `EQ.dc.html`, `RTL.dc.html`, `stage6-04` §4).
///
/// * Width: `V2Layout.rightPanelWidth` (`360 px`), clamped safely if the
///   parent provides a narrower constraint (`320..360`).
/// * Material: matte (`V2SurfaceKind.matte`, `e3`) in docked mode (0 blurs),
///   glass (`V2SurfaceKind.glass`, `e3`) in overlay mode (at most 1
///   `BackdropFilter` honoring `GlassScope` and `GlassBlurBudget`).
/// * Header: 3-tab `V2SegmentedControl` (Queue / Lyrics / EQ) driven by
///   [shellController], Expand button (`onExpand(activeTab)`), and Close button.
/// * RTL: naturally placed on the end side (left in Arabic) by `V2Shell` and
///   uses directional layout throughout.
class V2SidePanel extends StatelessWidget {
  /// Shell controller owning panel open/closed state and active tab.
  final ShellController shellController;

  /// Queue tab controller.
  final QueuePanelController queueController;

  /// Lyrics tab controller.
  final LyricsPanelController lyricsController;

  /// Equalizer tab controller.
  final EqPanelController eqController;

  /// Whether the panel is rendered as an overlay (glass) vs docked (matte).
  final bool isOverlay;

  /// Callback invoked when the user taps the Expand icon for the active tab.
  final ValueChanged<ShellSidePanelTab>? onExpand;

  /// Optional callback for the Queue empty-state action button.
  final VoidCallback? onBrowseLibrary;

  /// Optional width override (defaults to `V2Layout.rightPanelWidth` = 360).
  final double width;

  /// Creates a [V2SidePanel].
  const V2SidePanel({
    super.key,
    required this.shellController,
    required this.queueController,
    required this.lyricsController,
    required this.eqController,
    this.isOverlay = false,
    this.onExpand,
    this.onBrowseLibrary,
    this.width = V2Layout.dockedPanelWidth,
  });

  /// Returns `true` when [windowWidth] is narrow enough to use overlay (glass)
  /// mode instead of docked (matte) mode.
  static bool shouldUseOverlay(double windowWidth) =>
      windowWidth < kV2SidePanelOverlayBreakpoint;

  String _expandTooltipForTab(BuildContext context, ShellSidePanelTab tab) {
    return switch (tab) {
      ShellSidePanelTab.queue => context.t('sidePanel.expandQueue'),
      ShellSidePanelTab.lyrics => context.t('sidePanel.expandLyrics'),
      ShellSidePanelTab.eq => context.t('sidePanel.expandEq'),
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final openDuration =
        reduceMotion ? Duration.zero : V2ComponentTokens.panelSlideDuration;

    return ListenableBuilder(
      listenable: shellController,
      builder: (context, _) {
        final isOpen = shellController.sidePanelOpen;
        final activeTab = shellController.sidePanelTab;

        return AnimatedSwitcher(
          duration: openDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: !isOpen
              ? const SizedBox.shrink(key: Key('v2_side_panel_closed'))
              : Semantics(
                  key: const Key('v2_side_panel_open'),
                  container: true,
                  label: context.t('sidePanel.panelLabel'),
                  child: FocusTraversalGroup(
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final resolvedWidth = constraints.maxWidth.isFinite
                            ? width.clamp(0.0, constraints.maxWidth)
                            : width;

                        return SizedBox(
                          width: resolvedWidth,
                          child: V2Surface(
                            key: const Key('v2_side_panel_surface'),
                            kind: isOverlay
                                ? V2SurfaceKind.glass
                                : V2SurfaceKind.matte,
                            elevation: V2SurfaceElevation.e3,
                            backgroundColor:
                                isOverlay ? null : tokens.surface1,
                            borderRadius: V2Layout.sidebarCollapsedPanelRadius,
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              V2Space.s3,
                              V2Space.s4,
                              V2Space.s3,
                              V2Space.s3,
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildHeader(context, activeTab),
                                Expanded(
                                  child: _buildBody(activeTab),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, ShellSidePanelTab activeTab) {
    final expandLabel = _expandTooltipForTab(context, activeTab);

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        V2Space.s1,
        0.0,
        V2Space.s1,
        V2Space.s3,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: AlignmentDirectional.centerStart,
                child: V2SegmentedControl<ShellSidePanelTab>(
                  key: const Key('v2_side_panel_tabs'),
                  value: activeTab,
                  semanticLabel: context.t('sidePanel.panelLabel'),
                  options: [
                    V2SegmentedOption<ShellSidePanelTab>(
                      value: ShellSidePanelTab.queue,
                      label: context.t('queue.title'),
                    ),
                    V2SegmentedOption<ShellSidePanelTab>(
                      value: ShellSidePanelTab.lyrics,
                      label: context.t('lyrics.title'),
                    ),
                    V2SegmentedOption<ShellSidePanelTab>(
                      value: ShellSidePanelTab.eq,
                      label: context.t('sidePanel.eqTab'),
                    ),
                  ],
                  onChanged: shellController.setSidePanelTab,
                ),
              ),
            ),
          ),
          const SizedBox(width: V2Space.s1),
          V2Button.icon(
            key: const Key('v2_side_panel_expand_button'),
            icon: Icons.open_in_full_rounded,
            semanticLabel: expandLabel,
            tooltip: expandLabel,
            variant: V2ButtonVariant.ghost,
            size: V2ButtonSize.md,
            matchTextDirection: true,
            onPressed: onExpand != null ? () => onExpand!(activeTab) : null,
          ),
          V2Button.icon(
            key: const Key('v2_side_panel_close_button'),
            icon: Icons.close_rounded,
            semanticLabel: context.t('sidePanel.close'),
            tooltip: context.t('sidePanel.close'),
            variant: V2ButtonVariant.ghost,
            size: V2ButtonSize.md,
            onPressed: shellController.closeSidePanel,
          ),
        ],
      ),
    );
  }

  Widget _buildBody(ShellSidePanelTab activeTab) {
    return switch (activeTab) {
      ShellSidePanelTab.queue => V2QueuePanelTab(
          key: const ValueKey('v2_side_panel_queue_tab'),
          controller: queueController,
          onBrowseLibrary: onBrowseLibrary,
        ),
      ShellSidePanelTab.lyrics => V2LyricsPanelTab(
          key: const ValueKey('v2_side_panel_lyrics_tab'),
          controller: lyricsController,
        ),
      ShellSidePanelTab.eq => V2EqPanelTab(
          key: const ValueKey('v2_side_panel_eq_tab'),
          controller: eqController,
        ),
    };
  }
}

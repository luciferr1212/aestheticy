import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show Clipboard, ClipboardData, KeyDownEvent, KeyRepeatEvent;

import '../../features/track_info/track_info_controller.dart';
import '../../features/track_info/track_info_state.dart';
import '../../ui/artist_names/artist_name_scope.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../../ui/settings/app_shortcuts.dart';
import '../components/v2_artwork.dart';
import '../components/v2_badges.dart';
import '../components/v2_button.dart';
import '../components/v2_surface.dart';
import '../player_bar/v2_player_bar.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import 'v2_track_info_signal_path.dart';

/// Non-token Track info popover geometry constants from `TrackInfo.dc.html`
/// and `stage6-06-fullscreen-search-states-spec.md` §7.
const double kV2TrackInfoPopoverWidth = 400.0;
const double kV2TrackInfoCoverSize = 64.0;
const double kV2TrackInfoHeaderGap = 14.0;
const double kV2TrackInfoTitleFontSize = 17.0;
const double kV2TrackInfoSectionHeaderBottom = 6.0;
const double kV2TrackInfoBadgeGap = 6.0;
const double kV2TrackInfoRowHeight = V2Layout.controlHeightSm; // 28 px
const double kV2TrackInfoPathTopGap = 14.0;
const double kV2TrackInfoFooterTopGap = 10.0;
const double kV2TrackInfoAnchorStartExpanded =
    V2Layout.gutter + V2Layout.sidebarWidth + V2Layout.gutter; // 288 px
const double kV2TrackInfoAnchorStartCompact =
    V2Layout.gutter + V2Layout.sidebarCollapsed + V2Layout.gutter; // 120 px

/// Anchored glass overlay host for [V2TrackInfoPopover] positioned above the
/// player bar quality chip (`TrackInfo.dc.html`).
///
/// * Handles `Esc` (via `app_shortcuts.dart`) and outside-click dismissal.
/// * Restores keyboard focus to [anchorFocusNode] (or previous focus owner)
///   when closed.
/// * Mirrors anchor alignment in RTL (`AlignmentDirectional.bottomStart`).
class V2TrackInfoOverlay extends StatefulWidget {
  /// Whether the Track info popover is currently visible.
  final bool isOpen;

  /// Pure read-only controller supplying track metadata and signal path state.
  final TrackInfoController controller;

  /// Called when the user dismisses the popover via Esc, outside click, or Close.
  final VoidCallback onClose;

  /// Optional focus node of the player bar quality chip to restore focus on close.
  final FocusNode? anchorFocusNode;

  /// Whether the shell sidebar is currently compact (adjusts start anchor offset).
  final bool sidebarCompact;

  /// Bottom offset above the window floor (defaults to `120 px` above the player bar).
  final double bottomOffset;

  /// Optional feedback callback invoked when the file path is copied.
  final ValueChanged<String>? onCopyFeedback;

  /// Creates a [V2TrackInfoOverlay].
  const V2TrackInfoOverlay({
    super.key,
    required this.isOpen,
    required this.controller,
    required this.onClose,
    this.anchorFocusNode,
    this.sidebarCompact = false,
    this.bottomOffset = kV2PlayerBarPopupBottomOffset,
    this.onCopyFeedback,
  });

  @override
  State<V2TrackInfoOverlay> createState() => _V2TrackInfoOverlayState();
}

class _V2TrackInfoOverlayState extends State<V2TrackInfoOverlay> {
  final FocusScopeNode _scopeNode = FocusScopeNode(debugLabel: 'V2TrackInfoScope');
  final FocusNode _closeFocusNode = FocusNode(debugLabel: 'V2TrackInfoClose');
  FocusNode? _savedFocusNode;

  @override
  void initState() {
    super.initState();
    if (widget.isOpen) {
      _captureAndFocus();
    }
  }

  @override
  void didUpdateWidget(covariant V2TrackInfoOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.isOpen && widget.isOpen) {
      _captureAndFocus();
    } else if (oldWidget.isOpen && !widget.isOpen) {
      _restoreFocus();
    }
  }

  @override
  void dispose() {
    _scopeNode.dispose();
    _closeFocusNode.dispose();
    super.dispose();
  }

  void _captureAndFocus() {
    final current = FocusManager.instance.primaryFocus;
    if (current != null && current != _scopeNode && current != _closeFocusNode) {
      _savedFocusNode = current;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && widget.isOpen && _closeFocusNode.canRequestFocus) {
        _closeFocusNode.requestFocus();
      }
    });
  }

  void _restoreFocus() {
    final target = widget.anchorFocusNode ?? _savedFocusNode;
    _savedFocusNode = null;
    if (target != null && target.canRequestFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && !widget.isOpen && target.canRequestFocus) {
          target.requestFocus();
        }
      });
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (matchesShortcut(event, AppShortcutId.back)) {
      widget.onClose();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final duration =
        reduceMotion ? Duration.zero : V2ComponentTokens.overlayDuration;

    return AnimatedSwitcher(
      duration: duration,
      switchInCurve: Curves.easeOutCubic,
      switchOutCurve: Curves.easeInCubic,
      child: !widget.isOpen
          ? const SizedBox.shrink(key: Key('v2_track_info_overlay_closed'))
          : _buildOpen(context),
    );
  }

  Widget _buildOpen(BuildContext context) {
    return FocusScope(
      key: const Key('v2_track_info_overlay_open'),
      node: _scopeNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth.isFinite
              ? constraints.maxWidth
              : 1440.0;
          final maxH = constraints.maxHeight.isFinite
              ? constraints.maxHeight
              : 900.0;

          final desiredStart = widget.sidebarCompact
              ? kV2TrackInfoAnchorStartCompact
              : kV2TrackInfoAnchorStartExpanded;
          final popoverWidth = math.min(
            kV2TrackInfoPopoverWidth,
            math.max(260.0, maxW - V2Layout.gutter * 2),
          );
          final maxStart = math.max(
            V2Layout.gutter,
            maxW - popoverWidth - V2Layout.gutter,
          );
          final clampedStart = math.min(desiredStart, maxStart);
          final maxPopoverHeight = math.max(
            240.0,
            maxH - widget.bottomOffset - V2Space.s4,
          );

          return Stack(
            children: [
              // Transparent click-outside dismissal barrier
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('v2_track_info_barrier'),
                  behavior: HitTestBehavior.translucent,
                  onTap: widget.onClose,
                  child: const SizedBox.expand(),
                ),
              ),

              // Anchored glass popover above player bar quality chip
              Align(
                alignment: AlignmentDirectional.bottomStart,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    start: clampedStart,
                    end: V2Layout.gutter,
                    bottom: widget.bottomOffset,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: popoverWidth,
                      maxHeight: maxPopoverHeight,
                    ),
                    child: V2TrackInfoPopover(
                      controller: widget.controller,
                      onClose: widget.onClose,
                      closeFocusNode: _closeFocusNode,
                      onCopyFeedback: widget.onCopyFeedback,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Anchored glass Track info & Signal Path popover (`TrackInfo.dc.html`,
/// `stage6-06-fullscreen-search-states-spec.md` §7).
///
/// * Single `V2Surface(kind: V2SurfaceKind.glass, glassTier: V2GlassTier.soft)`
///   container (at most one `BackdropFilter`, honouring `GlassScope` and
///   `GlassBlurBudget`).
/// * Displays only data present in `Track`, `AudioEngine`, and `EqController`;
///   absent values use the localized unknown placeholder (`signalPath.unknown`).
class V2TrackInfoPopover extends StatefulWidget {
  /// Read-only view-model controller.
  final TrackInfoController controller;

  /// Callback invoked when the user activates Close or presses `Esc`.
  final VoidCallback onClose;

  /// Optional [FocusNode] bound to the Close button (used by [V2TrackInfoOverlay]).
  final FocusNode? closeFocusNode;

  /// Optional callback invoked with a localized confirmation message after Copy path.
  final ValueChanged<String>? onCopyFeedback;

  /// Creates a [V2TrackInfoPopover].
  const V2TrackInfoPopover({
    super.key,
    required this.controller,
    required this.onClose,
    this.closeFocusNode,
    this.onCopyFeedback,
  });

  @override
  State<V2TrackInfoPopover> createState() => _V2TrackInfoPopoverState();
}

class _V2TrackInfoPopoverState extends State<V2TrackInfoPopover> {
  bool _copied = false;

  @override
  void didUpdateWidget(covariant V2TrackInfoPopover oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _copied = false;
    }
  }

  Future<void> _handleCopyPath() async {
    final state = widget.controller.state;
    if (!state.canCopyPath) return;

    bool ok;
    if (widget.controller.clipboardWriter != null) {
      ok = await widget.controller.copyPath();
    } else {
      await Clipboard.setData(ClipboardData(text: state.trackUri!));
      ok = true;
    }
    if (!mounted || !ok) return;
    setState(() => _copied = true);
    widget.onCopyFeedback?.call(context.t('signalPath.copied'));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: Semantics(
        scopesRoute: true,
        explicitChildNodes: true,
        label: context.t('trackInfo.title'),
        child: V2Surface(
          key: const Key('v2_track_info_popover'),
          kind: V2SurfaceKind.glass,
          glassTier: V2GlassTier.soft,
          elevation: V2SurfaceElevation.e4,
          borderRadius: V2Radius.lg,
          padding: const EdgeInsetsDirectional.all(V2Space.s5),
          child: ListenableBuilder(
            listenable: widget.controller,
            builder: (context, _) {
              final state = widget.controller.state;

              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _buildHeader(context, tokens, state),
                    _buildSectionHeader(
                      context.t('trackInfo.sectionQuality'),
                      tokens,
                    ),
                    _buildQualitySection(context, tokens, state),
                    _buildSectionHeader(
                      context.t('signalPath.title'),
                      tokens,
                    ),
                    V2TrackInfoSignalPathSection(state: state),
                    if (state.hasTrack) _buildFooter(context, tokens, state),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    BuildContext context,
    V2ThemeTokens tokens,
    TrackInfoState state,
  ) {
    final eyebrow = tokens.typography.uppercaseOverline
        ? context.t('trackInfo.title').toUpperCase()
        : context.t('trackInfo.title');
    final displayTitle = state.hasTrack
        ? (state.title ?? context.t('library.unknownTitle'))
        : context.t('player.noTrack');

    final String subtitleText;
    final Color subtitleColor;
    if (!state.hasTrack) {
      subtitleText = context.t('signalPath.nothingPlaying');
      subtitleColor = tokens.textTertiary;
    } else if (state.isMissingFile) {
      subtitleText = context.t('playerBar.missingFile');
      subtitleColor = tokens.warning;
    } else {
      final parts = <String>[];
      final rawArtist = state.artist;
      if (rawArtist != null && rawArtist.isNotEmpty) {
        parts.add(context.displayArtist(rawArtist));
      }
      if (state.album != null && state.album!.isNotEmpty) {
        parts.add(state.album!);
      }
      if (state.year != null) {
        parts.add(context.formatCountLocalized(state.year!));
      }
      subtitleText = parts.isEmpty ? '—' : parts.join(' · ');
      subtitleColor = tokens.textSecondary;
    }

    return Row(
      key: const Key('v2_track_info_header'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        V2Artwork(
          coverKey: state.coverKey,
          name: displayTitle,
          size: kV2TrackInfoCoverSize,
          customRadius: V2Radius.sm,
        ),
        const SizedBox(width: kV2TrackInfoHeaderGap),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                eyebrow,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.typography.overline.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
              BidiText(
                displayTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.typography.title.copyWith(
                  fontSize: kV2TrackInfoTitleFontSize,
                  fontWeight: FontWeight.w800,
                  color: state.hasTrack && !state.isMissingFile
                      ? tokens.textPrimary
                      : tokens.textTertiary,
                ),
              ),
              BidiText(
                subtitleText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.typography.body.copyWith(
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: kV2TrackInfoHeaderGap),
        FocusTraversalOrder(
          order: const NumericFocusOrder(1.0),
          child: V2Button.icon(
            key: const Key('v2_track_info_close_button'),
            focusNode: widget.closeFocusNode,
            icon: Icons.close_rounded,
            semanticLabel: context.t('common.close'),
            tooltip: context.t('common.close'),
            variant: V2ButtonVariant.ghost,
            size: V2ButtonSize.sm,
            onPressed: widget.onClose,
          ),
        ),
      ],
    );
  }

  Widget _buildSectionHeader(String label, V2ThemeTokens tokens) {
    final display = tokens.typography.uppercaseOverline
        ? label.toUpperCase()
        : label;
    return Padding(
      padding: const EdgeInsetsDirectional.only(
        top: V2Space.s4,
        bottom: kV2TrackInfoSectionHeaderBottom,
      ),
      child: Text(
        display,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tokens.typography.overline.copyWith(
          color: tokens.textTertiary,
        ),
      ),
    );
  }

  Widget _buildQualitySection(
    BuildContext context,
    V2ThemeTokens tokens,
    TrackInfoState state,
  ) {
    final arabicIndic = context.usesArabicIndicDigits;
    final unknown = context.t('signalPath.unknown');

    final formatVal = state.format ?? unknown;
    final bitDepthVal = TrackInfoFormatters.formatBitDepth(
      state.bitDepth,
      pattern: context.t('trackInfo.bitDepthValue'),
      unknown: unknown,
      arabicIndic: arabicIndic,
    );
    final sampleRateVal = TrackInfoFormatters.formatSampleRate(
      state.sampleRateHz,
      unknown: unknown,
      arabicIndic: arabicIndic,
    );
    final bitrateVal = TrackInfoFormatters.formatBitrate(
      state.bitrateKbps,
      unknown: unknown,
      arabicIndic: arabicIndic,
    );
    final channelsVal = TrackInfoFormatters.formatChannels(
      state.channels,
      mono: context.t('trackInfo.channelsMono'),
      stereo: context.t('trackInfo.channelsStereo'),
      multiPattern: context.t('trackInfo.channelsMulti'),
      unknown: unknown,
      arabicIndic: arabicIndic,
    );
    final fileSizeVal = TrackInfoFormatters.formatFileSize(
      state.fileSizeBytes,
      unknown: unknown,
      arabicIndic: arabicIndic,
    );

    return Column(
      key: const Key('v2_track_info_quality_section'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (state.badges.isNotEmpty)
          Padding(
            padding: const EdgeInsetsDirectional.only(
              bottom: kV2TrackInfoSectionHeaderBottom,
            ),
            child: Wrap(
              spacing: kV2TrackInfoBadgeGap,
              runSpacing: kV2TrackInfoBadgeGap,
              children: [
                for (final badge in state.badges)
                  V2Badge.neutral(
                    key: ValueKey('v2_track_info_badge_${badge.name}'),
                    label: _badgeLabel(context, tokens, badge),
                    forceLtr: badge == TrackInfoQualityBadgeKind.dsd,
                  ),
              ],
            ),
          ),
        _V2TrackInfoKeyValueRow(
          key: const Key('v2_track_info_row_format'),
          label: context.t('trackInfo.format'),
          value: formatVal,
          forceValueLtr: state.format != null,
        ),
        _V2TrackInfoKeyValueRow(
          key: const Key('v2_track_info_row_bit_depth'),
          label: context.t('signalPath.bitDepth'),
          value: bitDepthVal,
        ),
        _V2TrackInfoKeyValueRow(
          key: const Key('v2_track_info_row_sample_rate'),
          label: context.t('signalPath.sampleRate'),
          value: sampleRateVal,
          forceValueLtr: state.sampleRateHz != null,
        ),
        _V2TrackInfoKeyValueRow(
          key: const Key('v2_track_info_row_bitrate'),
          label: context.t('signalPath.bitrate'),
          value: bitrateVal,
          forceValueLtr: state.bitrateKbps != null,
        ),
        _V2TrackInfoKeyValueRow(
          key: const Key('v2_track_info_row_channels'),
          label: context.t('signalPath.channels'),
          value: channelsVal,
        ),
        _V2TrackInfoKeyValueRow(
          key: const Key('v2_track_info_row_file_size'),
          label: context.t('trackInfo.fileSize'),
          value: fileSizeVal,
          forceValueLtr: state.fileSizeBytes != null,
        ),
      ],
    );
  }

  String _badgeLabel(
    BuildContext context,
    V2ThemeTokens tokens,
    TrackInfoQualityBadgeKind badge,
  ) {
    final raw = switch (badge) {
      TrackInfoQualityBadgeKind.lossless => context.t('audio.quality.lossless'),
      TrackInfoQualityBadgeKind.hiRes => context.t('audio.quality.hiRes'),
      TrackInfoQualityBadgeKind.dsd => context.t('audio.quality.dsd'),
      TrackInfoQualityBadgeKind.lossy => context.t('signalPath.lossy'),
    };
    return tokens.typography.uppercaseOverline ? raw.toUpperCase() : raw;
  }

  Widget _buildFooter(
    BuildContext context,
    V2ThemeTokens tokens,
    TrackInfoState state,
  ) {
    final path = state.trackUri;
    if (path == null || path.trim().isEmpty) {
      return const SizedBox.shrink();
    }

    return Column(
      key: const Key('v2_track_info_footer'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: kV2TrackInfoPathTopGap),
        Directionality(
          textDirection: TextDirection.ltr,
          child: Text(
            path,
            key: const Key('v2_track_info_path'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.start,
            style: tokens.typography.caption.copyWith(
              fontWeight: FontWeight.w500,
              color: tokens.textTertiary,
            ),
          ),
        ),
        const SizedBox(height: kV2TrackInfoFooterTopGap),
        FocusTraversalOrder(
          order: const NumericFocusOrder(2.0),
          child: V2Button(
            key: const Key('v2_track_info_copy_path_button'),
            label: _copied
                ? context.t('signalPath.copied')
                : context.t('trackInfo.copyPath'),
            variant: V2ButtonVariant.ghost,
            size: V2ButtonSize.md,
            onPressed: state.canCopyPath ? _handleCopyPath : null,
          ),
        ),
      ],
    );
  }
}

class _V2TrackInfoKeyValueRow extends StatelessWidget {
  final String label;
  final String value;
  final bool forceValueLtr;

  const _V2TrackInfoKeyValueRow({
    super.key,
    required this.label,
    required this.value,
    this.forceValueLtr = false,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    Widget valueWidget = Text(
      value,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.end,
      style: tokens.typography.body.copyWith(
        fontWeight: FontWeight.w600,
        color: tokens.textPrimary,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    if (forceValueLtr) {
      valueWidget = Directionality(
        textDirection: TextDirection.ltr,
        child: valueWidget,
      );
    }

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kV2TrackInfoRowHeight),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.typography.body.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: V2Space.s3),
          Flexible(child: valueWidget),
        ],
      ),
    );
  }
}

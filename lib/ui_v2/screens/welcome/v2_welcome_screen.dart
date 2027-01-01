import 'dart:async';

import 'package:flutter/material.dart';

import '../../../features/welcome/welcome_controller.dart';
import '../../../features/welcome/welcome_state.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../components/v2_button.dart';
import '../../components/v2_inputs.dart';
import '../../components/v2_surface.dart';
import '../../patterns/v2_empty_error.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';

/// Non-token Welcome card measurements traced to `Welcome.dc.html` & `stage6-06` §2.
const double kV2WelcomeCardMaxWidth = 720.0;
const double kV2WelcomeCardPadding = V2Space.s10; // 40 px
const double kV2WelcomeCardCompactPadding = V2Space.s6; // 24 px for tight viewports
const double kV2WelcomeCompactBreakpoint = 640.0;
const double kV2WelcomeCardRadius = V2Radius.xl; // 28 px
const double kV2WelcomeLogoSize = 56.0;
const double kV2WelcomeLogoRadius = 16.0;
const double kV2WelcomeLogoIconSize = 28.0;
const double kV2WelcomeTitleFontSize = 30.0;
const double kV2WelcomeTitleLineHeight = 36.0;
const double kV2WelcomeTitleTrackingEm = -0.02;
const double kV2WelcomeFieldWidth = 320.0;
const double kV2WelcomeFieldHeight = 36.0;
const double kV2WelcomeFieldTopGap = 10.0;
const double kV2WelcomeGlowWidth = 500.0;
const double kV2WelcomeGlowHeight = 440.0;

/// First-run and empty-library Welcome screen (`Welcome.dc.html`, `stage6-06` §2).
///
/// Renders strictly over [WelcomeController]:
/// * `noFolders`: Logo mark, localized `welcome.title`/`welcome.description`,
///   optional first-run name field (max 40 chars, hidden once saved), primary
///   `Add music folder` CTA, and calm drag-and-drop hint.
/// * `scanning`: P2b [V2Progress.card] with live tracks-found/skipped counts
///   (Arabic-Indic digits supported) and `Cancel` forwarding to `ScanService`.
/// * `scanError`: P2b [V2ErrorState.inline] with localized `AppError` message
///   and retry action.
/// * `emptyLibrary`: Calm recessed well notice with localized folder count,
///   primary `Rescan` CTA, and secondary `Add music folder` CTA.
/// * Matte `surface1` card with `e2` elevation and calm radial accent tint glow
///   (zero blur surfaces consumed).
class V2WelcomeScreen extends StatefulWidget {
  /// Controller providing first-run / empty-library state and scan actions.
  final WelcomeController controller;

  /// Optional drag-and-drop hover state highlighting the card border and hint.
  final bool isDragHovering;

  /// Optional external focus node for the name input field (useful in tests).
  final FocusNode? nameFocusNode;

  /// Creates a [V2WelcomeScreen].
  const V2WelcomeScreen({
    super.key,
    required this.controller,
    this.isDragHovering = false,
    this.nameFocusNode,
  });

  @override
  State<V2WelcomeScreen> createState() => _V2WelcomeScreenState();
}

class _V2WelcomeScreenState extends State<V2WelcomeScreen> {
  final TextEditingController _nameController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  void _handleAddFolder() {
    unawaited(
      widget.controller.addFolder(pendingUserName: _nameController.text),
    );
  }

  void _handleRescan() {
    unawaited(widget.controller.rescan());
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return Material(
      type: MaterialType.transparency,
      child: ColoredBox(
        key: const Key('v2_welcome_screen'),
        color: tokens.ground,
        child: Stack(
          children: [
            // Calm ambient glow behind the welcome card (`Welcome.dc.html`: 500×440,
            // sand 10% -> fallback tokens.tintNowPlayingRow 8%, zero blur layers).
          Positioned.fill(
            child: IgnorePointer(
              child: Center(
                child: Container(
                  width: kV2WelcomeGlowWidth,
                  height: kV2WelcomeGlowHeight,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        tokens.tintNowPlayingRow,
                        tokens.ground.withValues(alpha: 0.0),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Centered scrollable card container (overflow-safe across 1000×600..1920×1080)
          LayoutBuilder(
            builder: (context, constraints) {
              final isCompact =
                  constraints.maxWidth < kV2WelcomeCompactBreakpoint ||
                  constraints.maxHeight < kV2WelcomeCompactBreakpoint;
              final cardPadding = isCompact
                  ? kV2WelcomeCardCompactPadding
                  : kV2WelcomeCardPadding;

              return Center(
                child: SingleChildScrollView(
                  padding: const EdgeInsetsDirectional.all(V2Space.s6),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: kV2WelcomeCardMaxWidth,
                    ),
                    child: ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) {
                        return _buildCard(
                          context,
                          tokens,
                          widget.controller.state,
                          cardPadding: cardPadding,
                        );
                      },
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
      ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    V2ThemeTokens tokens,
    WelcomeState state, {
    required double cardPadding,
  }) {
    return FocusTraversalGroup(
      policy: OrderedTraversalPolicy(),
      child: V2Surface(
        key: const Key('v2_welcome_card'),
        kind: V2SurfaceKind.matte,
        elevation: V2SurfaceElevation.e2,
        backgroundColor: tokens.surface1,
        borderRadius: kV2WelcomeCardRadius,
        borderColor: widget.isDragHovering ? tokens.accent : null,
        borderWidth: widget.isDragHovering ? 1.5 : 0.0,
        padding: EdgeInsetsDirectional.all(cardPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(context, tokens),
            if (state.showNameField && state.phase != WelcomePhase.ready)
              _buildNameSection(context, tokens, state),
            _buildPhaseBody(context, tokens, state),
            _buildActionRow(context, state),
            _buildDropHint(context, tokens),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, V2ThemeTokens tokens) {
    final isArabic = !tokens.typography.uppercaseOverline;
    final titleSize = isArabic
        ? kV2WelcomeTitleFontSize + V2FontTokens.arabicSizeDelta
        : kV2WelcomeTitleFontSize;
    final titleHeight = isArabic
        ? (kV2WelcomeTitleLineHeight / kV2WelcomeTitleFontSize) *
            V2FontTokens.arabicLineHeightMultiplier
        : kV2WelcomeTitleLineHeight / kV2WelcomeTitleFontSize;
    final titleTracking =
        isArabic ? 0.0 : titleSize * kV2WelcomeTitleTrackingEm;

    return Row(
      key: const Key('v2_welcome_header'),
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(
          key: const Key('v2_welcome_logo_mark'),
          width: kV2WelcomeLogoSize,
          height: kV2WelcomeLogoSize,
          decoration: BoxDecoration(
            color: tokens.accent,
            borderRadius: BorderRadius.circular(kV2WelcomeLogoRadius),
          ),
          child: Center(
            child: Icon(
              Icons.graphic_eq,
              size: kV2WelcomeLogoIconSize,
              color: tokens.textOnAccent,
            ),
          ),
        ),
        const SizedBox(width: V2Space.s4),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                context.t('welcome.title'),
                style: tokens.typography.displayS.copyWith(
                  fontSize: titleSize,
                  height: titleHeight,
                  fontWeight: FontWeight.w800,
                  letterSpacing: titleTracking,
                  color: tokens.textPrimary,
                ),
              ),
              const SizedBox(height: V2Space.s1),
              Text(
                context.t('welcome.description'),
                style: tokens.typography.bodyL.copyWith(
                  color: tokens.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildNameSection(
    BuildContext context,
    V2ThemeTokens tokens,
    WelcomeState state,
  ) {
    final promptText = tokens.typography.uppercaseOverline
        ? context.t('welcome.prompt').toUpperCase()
        : context.t('welcome.prompt');

    return Column(
      key: const Key('v2_welcome_name_section'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: V2Space.s8),
        Text(
          promptText,
          style: tokens.typography.overline.copyWith(
            color: tokens.textTertiary,
          ),
        ),
        const SizedBox(height: kV2WelcomeFieldTopGap),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: kV2WelcomeFieldWidth),
          child: FocusTraversalOrder(
            order: const NumericFocusOrder(1.0),
            child: V2TextField(
              key: const Key('v2_welcome_name_field'),
              controller: _nameController,
              focusNode: widget.nameFocusNode,
              height: kV2WelcomeFieldHeight,
              maxLength: kWelcomeMaxUserNameLength,
              enabled: !state.isScanning,
              hintText: context.t('welcome.namePlaceholder'),
              semanticLabel: context.t('welcome.prompt'),
              onSubmitted: (_) => _handleAddFolder(),
            ),
          ),
        ),
        const SizedBox(height: V2Space.s2),
        Text(
          context.t('welcome.nameHelper'),
          style: tokens.typography.bodyS.copyWith(
            color: tokens.textSecondary,
          ),
        ),
      ],
    );
  }

  Widget _buildPhaseBody(
    BuildContext context,
    V2ThemeTokens tokens,
    WelcomeState state,
  ) {
    switch (state.phase) {
      case WelcomePhase.noFolders:
        return const SizedBox.shrink();

      case WelcomePhase.scanning:
        final arabicIndic = context.usesArabicIndicDigits;
        final foundStr = context.formatCountLocalized(state.scanFound);
        final skippedStr = context.formatCountLocalized(state.scanErrors);
        final detail = state.scanErrors > 0
            ? '$foundStr ${context.t('scan.tracksFound')} · $skippedStr ${context.t('scan.skipped')}'
            : '$foundStr ${context.t('scan.tracksFound')}';
        final percentLabel = state.isDeterminateProgress
            ? localizeDigits(
                '${state.scanProgressPercent}%',
                arabicIndic: arabicIndic,
              )
            : null;

        return Padding(
          padding: const EdgeInsetsDirectional.only(top: V2Space.s6),
          child: V2Progress.card(
            key: const Key('v2_welcome_scan_progress'),
            label: context.t('scan.title'),
            state: state.isDeterminateProgress
                ? V2ProgressState.determinate
                : V2ProgressState.indeterminate,
            value: state.scanProgressFraction,
            valueLabel: percentLabel,
            detail: detail,
            actionLabel: context.t('common.cancel'),
            onAction: widget.controller.cancelScan,
          ),
        );

      case WelcomePhase.scanError:
        final messageKey =
            state.lastError?.messageKey ?? 'error.folderAddFailed';
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: V2Space.s6),
          child: V2ErrorState.inline(
            key: const Key('v2_welcome_scan_error'),
            message: context.t(messageKey),
            retryLabel: context.t('common.retry'),
            onRetry:
                state.folderCount > 0 ? _handleRescan : _handleAddFolder,
          ),
        );

      case WelcomePhase.emptyLibrary:
        final folderSummary = context.t(
          'welcome.folderCountSummary',
          args: {'count': context.formatCountLocalized(state.folderCount)},
        );
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: V2Space.s6),
          child: V2Surface(
            key: const Key('v2_welcome_empty_library_notice'),
            kind: V2SurfaceKind.well,
            borderRadius: V2Radius.md,
            padding: const EdgeInsetsDirectional.all(V2Space.s4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.library_music_outlined,
                  size: 20.0,
                  color: tokens.textTertiary,
                ),
                const SizedBox(width: V2Space.s3),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t('tracks.emptyLibrary'),
                        style: tokens.typography.titleS.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: V2Space.s1),
                      Text(
                        context.t('welcome.emptyLibraryDescription'),
                        style: tokens.typography.body.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                      const SizedBox(height: V2Space.s1),
                      Text(
                        folderSummary,
                        style: tokens.typography.bodyS.copyWith(
                          color: tokens.textTertiary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );

      case WelcomePhase.ready:
        final readyDesc = context.t(
          'welcome.libraryReadyDescription',
          args: {
            'tracks': context.formatCountLocalized(state.trackCount),
            'folders': context.formatCountLocalized(state.folderCount),
          },
        );
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: V2Space.s6),
          child: V2Surface(
            key: const Key('v2_welcome_ready_notice'),
            kind: V2SurfaceKind.well,
            borderRadius: V2Radius.md,
            padding: const EdgeInsetsDirectional.all(V2Space.s4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  size: 20.0,
                  color: tokens.success,
                ),
                const SizedBox(width: V2Space.s3),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.t('welcome.libraryReadyTitle'),
                        style: tokens.typography.titleS.copyWith(
                          color: tokens.textPrimary,
                        ),
                      ),
                      const SizedBox(height: V2Space.s1),
                      Text(
                        readyDesc,
                        style: tokens.typography.body.copyWith(
                          color: tokens.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
    }
  }

  Widget _buildActionRow(BuildContext context, WelcomeState state) {
    final isEmptyLibrary = state.phase == WelcomePhase.emptyLibrary;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: V2Space.s8),
      child: Align(
        alignment: AlignmentDirectional.centerEnd,
        child: Wrap(
          alignment: WrapAlignment.end,
          spacing: V2Space.s3,
          runSpacing: V2Space.s2,
          children: [
            FocusTraversalOrder(
              order: const NumericFocusOrder(2.0),
              child: V2Button(
                key: const Key('v2_welcome_add_folder_button'),
                label: context.t('welcome.addFolder'),
                icon: Icons.add_rounded,
                variant: isEmptyLibrary
                    ? V2ButtonVariant.secondary
                    : V2ButtonVariant.primary,
                size: V2ButtonSize.lg,
                onPressed: state.canAddFolder ? _handleAddFolder : null,
              ),
            ),
            if (isEmptyLibrary)
              FocusTraversalOrder(
                order: const NumericFocusOrder(3.0),
                child: V2Button(
                  key: const Key('v2_welcome_rescan_button'),
                  label: context.t('folders.rescan'),
                  icon: Icons.refresh_rounded,
                  variant: V2ButtonVariant.primary,
                  size: V2ButtonSize.lg,
                  onPressed: state.canRescan ? _handleRescan : null,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildDropHint(BuildContext context, V2ThemeTokens tokens) {
    final hintText = widget.isDragHovering
        ? context.t('drop.addFolderTitle')
        : context.t('welcome.dropHint');

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: V2Space.s5),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 1.0,
            color: tokens.borderSubtle,
          ),
          const SizedBox(height: V2Space.s4),
          Row(
            key: const Key('v2_welcome_drop_hint'),
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Icon(
                Icons.library_music_outlined,
                size: 16.0,
                color: widget.isDragHovering
                    ? tokens.accent
                    : tokens.textTertiary,
              ),
              const SizedBox(width: V2Space.s2),
              Expanded(
                child: Text(
                  hintText,
                  style: tokens.typography.bodyS.copyWith(
                    color: widget.isDragHovering
                        ? tokens.accentText
                        : tokens.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

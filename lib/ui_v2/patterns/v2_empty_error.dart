import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../components/v2_button.dart';
import '../components/v2_inputs.dart';
import '../components/v2_surface.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

part 'v2_progress_and_validation.dart';

/// Shared semantic tone for UI v2 patterns (`stage6-08-patterns-spec.md` §0).
enum V2Tone {
  /// Neutral informational tone (no status colour token; uses primary text).
  info,

  /// Success tone (`status.success`).
  success,

  /// Warning tone (`status.warning`).
  warning,

  /// Danger tone (`status.danger`).
  danger,
}

(IconData, Color) _resolveToneVisual(V2Tone tone, V2ThemeTokens tokens) {
  return switch (tone) {
    V2Tone.info => (Icons.info_outline_rounded, tokens.textPrimary),
    V2Tone.success => (Icons.check_rounded, tokens.success),
    V2Tone.warning => (Icons.warning_amber_rounded, tokens.warning),
    V2Tone.danger => (Icons.warning_amber_rounded, tokens.danger),
  };
}

/// Persistent single-line strip at the top of content (`PatternBanner.dc.html`).
class V2Banner extends StatelessWidget {
  /// Semantic tone controlling icon and 30% ring colour.
  final V2Tone tone;

  /// Already localized single-line message text.
  final String message;

  /// Optional single secondary action label (32 px button).
  final String? actionLabel;

  /// Callback invoked when the action button is pressed.
  final VoidCallback? onAction;

  /// Whether a trailing close icon button is shown.
  final bool closable;

  /// Callback invoked when the close icon button is pressed.
  final VoidCallback? onClose;

  /// Creates a [V2Banner].
  const V2Banner({
    super.key,
    required this.tone,
    required this.message,
    this.actionLabel,
    this.onAction,
    this.closable = false,
    this.onClose,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final (iconData, toneColor) = _resolveToneVisual(tone, tokens);
    final ringColor = switch (tone) {
      V2Tone.info => tokens.borderStrong,
      V2Tone.success => tokens.successRing,
      V2Tone.warning => tokens.warningRing,
      V2Tone.danger => tokens.dangerBorder,
    };

    return Semantics(
      container: true,
      liveRegion: tone == V2Tone.danger || tone == V2Tone.warning,
      child: V2Surface(
        kind: V2SurfaceKind.matte,
        elevation: V2SurfaceElevation.e2,
        height: V2SystemUi.bannerHeight,
        borderRadius: V2Radius.coverGrid,
        backgroundColor: tokens.surface2,
        borderColor: ringColor,
        borderWidth: 1.0,
        padding: EdgeInsetsDirectional.fromSTEB(
          V2Space.s4,
          0.0,
          closable ? V2Space.s2 : V2Space.s3,
          0.0,
        ),
        child: Row(
          children: [
            Icon(iconData, size: 18.0, color: toneColor),
            const SizedBox(width: V2Space.s3),
            Expanded(
              child: Text(
                message,
                style: tokens.typography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: tokens.textPrimary,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (actionLabel != null && onAction != null) ...[
              const SizedBox(width: V2Space.s3),
              V2Button(
                label: actionLabel!,
                variant: V2ButtonVariant.secondary,
                size: V2ButtonSize.md,
                onPressed: onAction,
              ),
            ],
            if (closable) ...[
              const SizedBox(width: V2Space.s2),
              V2Button.icon(
                icon: Icons.close_rounded,
                semanticLabel: context.t('common.close'),
                variant: V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: onClose,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Nothing-to-show empty state (`PatternEmpty.dc.html`).
class V2EmptyState extends StatelessWidget {
  /// Icon rendered inside the recessed well tile.
  final IconData icon;

  /// Already localized heading (`28/34/800` page, `14/20/700` compact).
  final String title;

  /// Already localized explanatory message.
  final String description;

  /// Optional primary action button label.
  final String? actionLabel;

  /// Optional leading icon for the action button.
  final IconData? actionIcon;

  /// Callback for the action button.
  final VoidCallback? onAction;

  /// Optional secondary hint text below actions (page layout only).
  final String? hint;

  /// Whether to render the compact panel/card variant (300 wide).
  final bool compact;

  /// Creates a page-level [V2EmptyState].
  const V2EmptyState({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
    this.hint,
    this.compact = false,
  });

  /// Creates a compact panel/card [V2EmptyState].
  const V2EmptyState.compact({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
    this.actionLabel,
    this.actionIcon,
    this.onAction,
  })  : hint = null,
        compact = true;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final maxWidth = compact ? 300.0 : 460.0;
    final tileSize = compact ? 56.0 : 72.0;
    final tileRadius = compact ? 16.0 : V2Radius.lg;
    final iconSize = compact ? 26.0 : 32.0;

    final titleStyle = compact
        ? tokens.typography.titleS.copyWith(color: tokens.textPrimary)
        : tokens.typography.displayS.copyWith(color: tokens.textPrimary);
    final bodyStyle = compact
        ? tokens.typography.body.copyWith(color: tokens.textSecondary)
        : tokens.typography.bodyL.copyWith(
            color: tokens.textSecondary,
            height: 22.0 / 14.0,
          );

    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            V2Surface(
              kind: V2SurfaceKind.well,
              width: tileSize,
              height: tileSize,
              borderRadius: tileRadius,
              child: Center(
                child: Icon(icon, size: iconSize, color: tokens.textTertiary),
              ),
            ),
            SizedBox(height: compact ? V2Space.s4 : 22.0),
            Text(title, textAlign: TextAlign.center, style: titleStyle),
            if (description.isNotEmpty) ...[
              SizedBox(height: compact ? V2Space.s1 : V2Space.s2),
              Text(description, textAlign: TextAlign.center, style: bodyStyle),
            ],
            if (actionLabel != null && onAction != null) ...[
              SizedBox(height: compact ? V2Space.s4 : 22.0),
              V2Button(
                label: actionLabel!,
                icon: actionIcon,
                variant: compact
                    ? V2ButtonVariant.secondary
                    : V2ButtonVariant.primary,
                size: compact ? V2ButtonSize.md : V2ButtonSize.lg,
                onPressed: onAction,
              ),
            ],
            if (!compact && hint != null && hint!.isNotEmpty) ...[
              const SizedBox(height: V2Space.s4),
              Text(
                hint!,
                textAlign: TextAlign.center,
                style: tokens.typography.bodyS.copyWith(
                  color: tokens.textTertiary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Content-area error state: page, compact, and inline (`PatternError.dc.html`).
class V2ErrorState extends StatelessWidget {
  /// Already localized title (unused for [V2ErrorState.inline]).
  final String title;

  /// Already localized plain-words message (single line in inline variant).
  final String message;

  /// Optional short technical code line (page variant only).
  final String? code;

  /// Optional retry button label (defaults to `common.retry`).
  final String? retryLabel;

  /// Optional retry action callback.
  final VoidCallback? onRetry;

  /// Optional secondary action button label (page variant only).
  final String? secondaryLabel;

  /// Optional secondary action callback (page variant only).
  final VoidCallback? onSecondary;

  final bool _compact;
  final bool _inline;

  /// Creates a page-level [V2ErrorState] (width 460).
  const V2ErrorState({
    super.key,
    required this.title,
    required this.message,
    this.code,
    this.retryLabel,
    this.onRetry,
    this.secondaryLabel,
    this.onSecondary,
  })  : _compact = false,
        _inline = false;

  /// Creates a compact panel/card [V2ErrorState] (width 300).
  const V2ErrorState.compact({
    super.key,
    required this.title,
    required this.message,
    this.retryLabel,
    this.onRetry,
  })  : code = null,
        secondaryLabel = null,
        onSecondary = null,
        _compact = true,
        _inline = false;

  /// Creates an inline error strip inside a card or list.
  const V2ErrorState.inline({
    super.key,
    required this.message,
    this.retryLabel,
    this.onRetry,
  })  : title = '',
        code = null,
        secondaryLabel = null,
        onSecondary = null,
        _compact = false,
        _inline = true;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final actionText = retryLabel ?? context.t('common.retry');

    if (_inline) {
      return Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: V2Space.s4,
            vertical: V2Space.s3,
          ),
          decoration: BoxDecoration(
            color: tokens.dangerInlineFill,
            borderRadius: BorderRadius.circular(V2Radius.coverGrid),
            border: Border.all(
              color: tokens.dangerBorder,
              width: 1.0,
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.warning_amber_rounded, size: 18.0, color: tokens.danger),
              const SizedBox(width: V2Space.s3),
              Expanded(
                child: Text(
                  message,
                  style: tokens.typography.body.copyWith(
                    color: tokens.textPrimary,
                  ),
                ),
              ),
              if (onRetry != null) ...[
                const SizedBox(width: V2Space.s3),
                V2Button(
                  label: actionText,
                  variant: V2ButtonVariant.secondary,
                  size: V2ButtonSize.md,
                  onPressed: onRetry,
                ),
              ],
            ],
          ),
        ),
      );
    }

    final maxWidth = _compact ? 300.0 : 460.0;
    final tileSize = _compact ? 56.0 : 72.0;
    final tileRadius = _compact ? 16.0 : V2Radius.lg;
    final iconSize = _compact ? 26.0 : 32.0;

    final titleStyle = _compact
        ? tokens.typography.titleS.copyWith(color: tokens.textPrimary)
        : tokens.typography.displayS.copyWith(color: tokens.textPrimary);
    final bodyStyle = _compact
        ? tokens.typography.body.copyWith(color: tokens.textSecondary)
        : tokens.typography.bodyL.copyWith(
            color: tokens.textSecondary,
            height: 22.0 / 14.0,
          );

    return Semantics(
      liveRegion: true,
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: tileSize,
                height: tileSize,
                decoration: BoxDecoration(
                  color: tokens.dangerTileFill,
                  borderRadius: BorderRadius.circular(tileRadius),
                  border: Border.all(
                    color: tokens.dangerBorder,
                    width: 1.0,
                  ),
                ),
                child: Center(
                  child: Icon(
                    Icons.warning_amber_rounded,
                    size: iconSize,
                    color: tokens.danger,
                  ),
                ),
              ),
              SizedBox(height: _compact ? V2Space.s4 : 22.0),
              Text(title, textAlign: TextAlign.center, style: titleStyle),
              if (message.isNotEmpty) ...[
                SizedBox(height: _compact ? V2Space.s1 : V2Space.s2),
                Text(message, textAlign: TextAlign.center, style: bodyStyle),
              ],
              if (!_compact && code != null && code!.isNotEmpty) ...[
                const SizedBox(height: V2Space.s3),
                Text(
                  code!,
                  textAlign: TextAlign.center,
                  style: tokens.typography.bodyS.copyWith(
                    color: tokens.textTertiary,
                  ),
                ),
              ],
              if (onRetry != null || (onSecondary != null && secondaryLabel != null)) ...[
                SizedBox(height: _compact ? V2Space.s4 : 22.0),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: V2Space.s3,
                  runSpacing: V2Space.s2,
                  children: [
                    if (onRetry != null)
                      V2Button(
                        label: actionText,
                        variant: _compact
                            ? V2ButtonVariant.secondary
                            : V2ButtonVariant.primary,
                        size: _compact ? V2ButtonSize.md : V2ButtonSize.lg,
                        onPressed: onRetry,
                      ),
                    if (!_compact && secondaryLabel != null && onSecondary != null)
                      V2Button(
                        label: secondaryLabel!,
                        variant: V2ButtonVariant.secondary,
                        size: V2ButtonSize.lg,
                        onPressed: onSecondary,
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Single placeholder block for loading skeletons (`PatternLoading.dc.html`).
///
/// Sweeps a calm 1400 ms shimmer when motion is enabled, and renders a static
/// flat block (`7%` tint, zero animation controller) when `reduceMotion` is on.
class V2SkeletonBlock extends StatefulWidget {
  /// Optional fixed width (fills available width when null).
  final double? width;

  /// Block height in logical pixels.
  final double height;

  /// Corner radius (`4` text lines, `6` small cover, `8` title, `12` grid).
  final double borderRadius;

  /// Optional explicit reduced-motion override for tests.
  final bool? reduceMotionOverride;

  /// Creates a [V2SkeletonBlock].
  const V2SkeletonBlock({
    super.key,
    this.width,
    required this.height,
    this.borderRadius = 4.0,
    this.reduceMotionOverride,
  });

  @override
  State<V2SkeletonBlock> createState() => _V2SkeletonBlockState();
}

class _V2SkeletonBlockState extends State<V2SkeletonBlock>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  bool get _reduceMotion =>
      widget.reduceMotionOverride ??
      (GlassScope.maybeOf(context)?.reduceMotion ?? false);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncController();
  }

  @override
  void didUpdateWidget(covariant V2SkeletonBlock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.reduceMotionOverride != widget.reduceMotionOverride) {
      _syncController();
    }
  }

  void _syncController() {
    if (_reduceMotion) {
      _controller?.dispose();
      _controller = null;
    } else {
      _controller ??= AnimationController(
        vsync: this,
        duration: V2ComponentTokens.skeletonShimmerDuration,
      )..repeat();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final radius = BorderRadius.circular(widget.borderRadius);

    if (_reduceMotion || _controller == null) {
      return Container(
        width: widget.width,
        height: widget.height,
        decoration: BoxDecoration(
          color: tokens.skeletonReducedStatic,
          borderRadius: radius,
        ),
      );
    }

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    return AnimatedBuilder(
      animation: _controller!,
      builder: (context, _) {
        final t = _controller!.value;
        final shift = (isRtl ? (1.0 - t) : t) * 2.0 - 1.0;
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment(shift - 0.6, -0.15),
              end: Alignment(shift + 0.6, 0.15),
              colors: [
                tokens.skeletonBase,
                tokens.skeletonHighlight,
                tokens.skeletonBase,
              ],
              stops: V2ComponentTokens.skeletonStops,
            ),
          ),
        );
      },
    );
  }
}

/// Layout-matched skeleton presets (`PatternLoading.dc.html`).
abstract final class V2Skeleton {
  /// Card of 48 px track-list skeleton rows.
  static Widget listRows({int count = 4}) {
    return V2Surface(
      kind: V2SurfaceKind.matte,
      elevation: V2SurfaceElevation.e1,
      borderRadius: V2Radius.md,
      padding: const EdgeInsets.all(V2Radius.xs),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            const SizedBox(
              height: 48.0,
              child: Padding(
                padding: EdgeInsetsDirectional.symmetric(horizontal: 10.0),
                child: Row(
                  children: [
                    V2SkeletonBlock(width: 36.0, height: 36.0, borderRadius: 6.0),
                    SizedBox(width: 14.0),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          FractionallySizedBox(
                            widthFactor: 0.46,
                            child: V2SkeletonBlock(height: 12.0),
                          ),
                          SizedBox(height: 6.0),
                          FractionallySizedBox(
                            widthFactor: 0.28,
                            child: V2SkeletonBlock(height: 10.0),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 14.0),
                    V2SkeletonBlock(width: 32.0, height: 10.0),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// Row of 150 px album/playlist grid card skeletons.
  static Widget gridCards({int count = 3}) {
    return Wrap(
      spacing: V2Space.s5,
      runSpacing: V2Space.s5,
      children: [
        for (var i = 0; i < count; i++)
          const SizedBox(
            width: 150.0,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                V2SkeletonBlock(
                  width: 150.0,
                  height: 150.0,
                  borderRadius: V2Radius.coverGrid,
                ),
                SizedBox(height: 10.0),
                V2SkeletonBlock(width: 120.0, height: 12.0),
                SizedBox(height: 6.0),
                V2SkeletonBlock(width: 82.5, height: 10.0),
              ],
            ),
          ),
      ],
    );
  }

  /// Page header skeleton matching overline + display title + subtitle.
  static Widget pageHeader() {
    return const Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        V2SkeletonBlock(width: 90.0, height: 11.0),
        SizedBox(height: 10.0),
        V2SkeletonBlock(width: 260.0, height: 36.0, borderRadius: 8.0),
        SizedBox(height: 12.0),
        V2SkeletonBlock(width: 420.0, height: 14.0),
      ],
    );
  }
}

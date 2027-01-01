import 'package:flutter/material.dart';

import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';

/// Builds the UI v2 thin overlay [ScrollbarThemeData] from [V2ThemeTokens].
///
/// Spec (`stage6-03`): 8 px overlay thumb (`border.strong`), 10 px on hover,
/// rounded pill ends (`radius.full`), hidden after 1 s idle.
ScrollbarThemeData buildV2ScrollbarTheme(V2ThemeTokens tokens) {
  return ScrollbarThemeData(
    thumbVisibility: const WidgetStatePropertyAll<bool>(false),
    trackVisibility: const WidgetStatePropertyAll<bool>(false),
    interactive: true,
    radius: const Radius.circular(V2Radius.full),
    thickness: WidgetStateProperty.resolveWith<double>(
      (states) => states.contains(WidgetState.hovered) ||
              states.contains(WidgetState.dragged)
          ? V2Scrollbar.hoverThickness
          : V2Scrollbar.restThickness,
    ),
    thumbColor: WidgetStateProperty.resolveWith<Color>(
      (states) => states.contains(WidgetState.dragged)
          ? tokens.textTertiary
          : tokens.borderStrong,
    ),
    crossAxisMargin: V2Scrollbar.crossAxisMargin,
    mainAxisMargin: V2Scrollbar.mainAxisMargin,
  );
}

/// Applies the UI v2 thin overlay scrollbar theme to its subtree.
class V2ScrollbarTheme extends StatelessWidget {
  /// Descendant subtree that inherits the UI v2 scrollbar styling.
  final Widget child;

  /// Creates a [V2ScrollbarTheme].
  const V2ScrollbarTheme({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(scrollbarTheme: buildV2ScrollbarTheme(tokens)),
      child: child,
    );
  }
}

/// Thin overlay scrollbar wrapper matching `stage6-03` (`8 px` rest, `10 px`
/// hover, `radius.full`, `border.strong` thumb, fades after 1 s idle, mirrors
/// automatically in RTL via [Directionality]).
class V2Scrollbar extends StatefulWidget {
  /// Scrollable child widget.
  final Widget child;

  /// Optional [ScrollController] shared with [child].
  final ScrollController? controller;

  /// Whether the thumb stays visible while idle (defaults to `false`).
  final bool thumbVisibility;

  /// Whether the thumb is draggable (defaults to `true`).
  final bool interactive;

  /// Optional explicit scrollbar side; defaults to following [Directionality]
  /// (right in LTR, left in RTL).
  final ScrollbarOrientation? scrollbarOrientation;

  /// Rest thumb thickness in logical pixels (`stage6-03`).
  static const double restThickness = 8.0;

  /// Hover/dragged thumb thickness in logical pixels (`stage6-03`).
  static const double hoverThickness = 10.0;

  /// Outer inset from the viewport edge.
  static const double crossAxisMargin = 2.0;

  /// Inset at the start and end of the scroll track.
  static const double mainAxisMargin = V2Space.s1;

  /// Idle duration before fading out (`stage6-03`: 1 s).
  static const Duration idleFadeDelay = Duration(seconds: 1);

  /// Creates a [V2Scrollbar].
  const V2Scrollbar({
    super.key,
    required this.child,
    this.controller,
    this.thumbVisibility = false,
    this.interactive = true,
    this.scrollbarOrientation,
  });

  @override
  State<V2Scrollbar> createState() => _V2ScrollbarState();
}

class _V2ScrollbarState extends State<V2Scrollbar> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final motion = V2Motion.resolve(
      reduceMotion: reduceMotion,
      normalDuration: tokens.durationMicro,
      normalCurve: tokens.curveStandard,
    );

    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final orientation = widget.scrollbarOrientation ??
        (isRtl ? ScrollbarOrientation.left : ScrollbarOrientation.right);

    return MouseRegion(
      onEnter: (_) {
        if (!_hovered) setState(() => _hovered = true);
      },
      onExit: (_) {
        if (_hovered) setState(() => _hovered = false);
      },
      child: RawScrollbar(
        controller: widget.controller,
        thumbVisibility: widget.thumbVisibility,
        interactive: widget.interactive,
        thickness: _hovered
            ? V2Scrollbar.hoverThickness
            : V2Scrollbar.restThickness,
        radius: const Radius.circular(V2Radius.full),
        thumbColor: tokens.borderStrong,
        fadeDuration: motion.duration,
        timeToFade: V2Scrollbar.idleFadeDelay,
        crossAxisMargin: V2Scrollbar.crossAxisMargin,
        mainAxisMargin: V2Scrollbar.mainAxisMargin,
        scrollbarOrientation: orientation,
        child: widget.child,
      ),
    );
  }
}

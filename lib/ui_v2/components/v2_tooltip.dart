import 'dart:async';

import 'package:flutter/material.dart';

import '../../ui/glass/glass_scope.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_surface.dart';

/// Floating glass tooltip (`Components.dc.html`, `systemUi.tooltip`).
///
/// * Delay: `600 ms` (`V2SystemUi.tooltipDelayMs`).
/// * Height: `28` (`V2SystemUi.tooltipHeight`).
/// * Radius: `8` (`V2SystemUi.tooltipRadius`).
/// * Fade duration: `140 ms` (`motion.duration.micro`).
class V2Tooltip extends StatefulWidget {
  /// Already localized tooltip text.
  final String message;

  /// Optional trailing shortcut hint (rendered LTR with 8 px gap).
  final String? shortcut;

  /// Delay before showing the tooltip on pointer hover.
  final Duration waitDuration;

  /// Vertical gap between [child] and the tooltip bubble.
  final double verticalOffset;

  /// Target widget.
  final Widget child;

  /// Creates a [V2Tooltip].
  const V2Tooltip({
    super.key,
    required this.message,
    this.shortcut,
    this.waitDuration = const Duration(milliseconds: V2SystemUi.tooltipDelayMs),
    this.verticalOffset = 8.0,
    required this.child,
  });

  @override
  State<V2Tooltip> createState() => _V2TooltipState();
}

class _V2TooltipState extends State<V2Tooltip>
    with SingleTickerProviderStateMixin {
  final OverlayPortalController _portalController = OverlayPortalController();
  final LayerLink _layerLink = LayerLink();
  Timer? _showTimer;
  late final AnimationController _fadeCtrl;

  @override
  void initState() {
    super.initState();
    _fadeCtrl = AnimationController(
      vsync: this,
      duration: V2Motion.micro,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    _fadeCtrl.duration = reduceMotion ? V2Motion.reduced : V2Motion.micro;
  }

  void _onEnter() {
    _showTimer?.cancel();
    _showTimer = Timer(widget.waitDuration, () {
      if (!mounted) return;
      _portalController.show();
      _fadeCtrl.forward(from: 0.0);
    });
  }

  void _onExit() {
    _showTimer?.cancel();
    _showTimer = null;
    if (_portalController.isShowing) {
      _fadeCtrl.reverse().whenComplete(() {
        if (mounted && _fadeCtrl.isDismissed && _portalController.isShowing) {
          _portalController.hide();
        }
      });
    }
  }

  @override
  void dispose() {
    _showTimer?.cancel();
    _fadeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textDirection = Directionality.of(context);
    return CompositedTransformTarget(
      link: _layerLink,
      child: OverlayPortal(
        controller: _portalController,
        overlayChildBuilder: (overlayContext) {
          final tokens = V2ThemeTokens.of(context);
          return IgnorePointer(
            child: CompositedTransformFollower(
              link: _layerLink,
              showWhenUnlinked: false,
              targetAnchor: Alignment.topCenter,
              followerAnchor: Alignment.bottomCenter,
              offset: Offset(0.0, -widget.verticalOffset),
              child: Directionality(
                textDirection: textDirection,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: FadeTransition(
                    opacity: CurvedAnimation(
                      parent: _fadeCtrl,
                      curve: V2Motion.decelerate,
                    ),
                    child: V2Surface(
                      kind: V2SurfaceKind.glass,
                      elevation: V2SurfaceElevation.e4,
                      height: V2SystemUi.tooltipHeight,
                      borderRadius: V2SystemUi.tooltipRadius,
                      glassTier: V2GlassTier.soft,
                      padding: const EdgeInsetsDirectional.symmetric(
                        horizontal: 10.0,
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Text(
                            widget.message,
                            style: tokens.typography.bodyS.copyWith(
                              fontWeight: FontWeight.w600,
                              color: tokens.textPrimary,
                            ),
                            maxLines: 1,
                          ),
                          if (widget.shortcut != null &&
                              widget.shortcut!.isNotEmpty) ...[
                            const SizedBox(width: V2Space.s2),
                            Directionality(
                              textDirection: TextDirection.ltr,
                              child: Text(
                                widget.shortcut!,
                                style: tokens.typography.bodyS.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: tokens.textSecondary,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
        child: MouseRegion(
          cursor: SystemMouseCursors.basic,
          onEnter: (_) => _onEnter(),
          onExit: (_) => _onExit(),
          child: widget.child,
        ),
      ),
    );
  }
}

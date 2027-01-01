import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../ui/glass/glass_scope.dart';
import '../../ui/settings/app_shortcuts.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';
import 'v2_surface.dart';

/// Base class for entries displayed inside a [V2Menu].
sealed class V2MenuEntry {
  const V2MenuEntry();
}

/// Interactive row entry inside a [V2Menu] (`Components.dc.html`, `stage6-14`).
class V2MenuItem extends V2MenuEntry {
  /// Already localized row label.
  final String label;

  /// Optional leading icon (16 px inside a fixed 16 px slot).
  final IconData? icon;

  /// Optional trailing shortcut hint (rendered LTR in 11 px `textTertiary`).
  final String? shortcut;

  /// Optional callback invoked when the row is selected.
  final VoidCallback? onSelected;

  /// Whether the entry is disabled (renders in `textTertiary`, non-clickable).
  final bool enabled;

  /// Whether the entry represents a destructive action (`tokens.danger`).
  final bool isDanger;

  /// Optional trailing widget (e.g. checkmark or submenu chevron).
  final Widget? trailing;

  /// Whether to mirror [icon] in right-to-left layouts.
  final bool matchTextDirection;

  /// Creates a [V2MenuItem].
  const V2MenuItem({
    required this.label,
    this.icon,
    this.shortcut,
    this.onSelected,
    this.enabled = true,
    this.isDanger = false,
    this.trailing,
    this.matchTextDirection = false,
  });
}

/// 1 px horizontal separator inside a [V2Menu] (margin 4 vertical, 6 horizontal).
class V2MenuSeparator extends V2MenuEntry {
  /// Creates a [V2MenuSeparator].
  const V2MenuSeparator();
}

/// Floating glass context/overflow menu (`Components.dc.html`, `stage6-14`).
///
/// * Min width `220` (`V2SystemUi.contextMenuMinWidth`), max `280` by default.
/// * Padding `6`, radius `12` (`V2SystemUi.contextMenuRadius`), glass fill `0.66`.
/// * Row height `32` (`V2SystemUi.contextMenuItemHeight`), radius `6`, icon
///   slot `16`, shortcut `11` `textTertiary`, separator `1 px` white 10%.
class V2Menu extends StatefulWidget {
  /// Ordered list of menu items and separators.
  final List<V2MenuEntry> entries;

  /// Minimum menu width in logical pixels (defaults to 220).
  final double minWidth;

  /// Maximum menu width in logical pixels (defaults to 280).
  final double maxWidth;

  /// Optional callback fired after an item is selected (e.g. to close overlay).
  final VoidCallback? onClose;

  /// Whether to request focus on mount so arrow keys work immediately.
  final bool autofocus;

  /// Creates a [V2Menu].
  const V2Menu({
    super.key,
    required this.entries,
    this.minWidth = V2SystemUi.contextMenuMinWidth,
    this.maxWidth = V2SystemUi.contextMenuMaxWidth,
    this.onClose,
    this.autofocus = true,
  });

  @override
  State<V2Menu> createState() => _V2MenuState();
}

class _V2MenuState extends State<V2Menu> {
  int? _activeIndex;

  List<int> get _enabledIndices => [
        for (var i = 0; i < widget.entries.length; i++)
          if (widget.entries[i] is V2MenuItem &&
              (widget.entries[i] as V2MenuItem).enabled)
            i,
      ];

  void _moveHighlight(int delta) {
    final enabled = _enabledIndices;
    if (enabled.isEmpty) return;
    if (_activeIndex == null) {
      setState(() => _activeIndex = delta > 0 ? enabled.first : enabled.last);
      return;
    }
    final pos = enabled.indexOf(_activeIndex!);
    final nextPos = pos == -1
        ? (delta > 0 ? 0 : enabled.length - 1)
        : (pos + delta + enabled.length) % enabled.length;
    setState(() => _activeIndex = enabled[nextPos]);
  }

  void _activate(V2MenuItem item) {
    if (!item.enabled) return;
    item.onSelected?.call();
    widget.onClose?.call();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }
    if (isArrowDownKey(event)) {
      _moveHighlight(1);
      return KeyEventResult.handled;
    }
    if (isArrowUpKey(event)) {
      _moveHighlight(-1);
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && (isEnterKey(event) || isSpaceKey(event))) {
      final idx = _activeIndex;
      if (idx != null && idx >= 0 && idx < widget.entries.length) {
        final entry = widget.entries[idx];
        if (entry is V2MenuItem && entry.enabled) {
          _activate(entry);
          return KeyEventResult.handled;
        }
      }
    }
    if (event is KeyDownEvent && matchesShortcut(event, AppShortcutId.back)) {
      widget.onClose?.call();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final isRtl = Directionality.of(context) == TextDirection.rtl;

    return Focus(
      autofocus: widget.autofocus,
      onKeyEvent: _handleKeyEvent,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minWidth: widget.minWidth,
          maxWidth: widget.maxWidth,
        ),
        child: IntrinsicWidth(
          child: V2Surface(
            kind: V2SurfaceKind.glass,
            elevation: V2SurfaceElevation.e4,
            borderRadius: V2SystemUi.contextMenuRadius,
            glassTier: V2GlassTier.soft,
            padding: const EdgeInsets.all(V2Radius.xs),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < widget.entries.length; i++)
                  _buildEntry(context, tokens, isRtl, i, widget.entries[i]),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEntry(
    BuildContext context,
    V2ThemeTokens tokens,
    bool isRtl,
    int index,
    V2MenuEntry entry,
  ) {
    if (entry is V2MenuSeparator) {
      return Container(
        height: 1.0,
        margin: const EdgeInsets.symmetric(
          vertical: V2Space.s1,
          horizontal: V2Radius.xs,
        ),
        color: tokens.borderDefault,
      );
    }

    final item = entry as V2MenuItem;
    final highlighted = item.enabled && _activeIndex == index;
    final fg = !item.enabled
        ? tokens.textTertiary
        : item.isDanger
            ? tokens.danger
            : tokens.textPrimary;

    Widget? iconWidget;
    if (item.icon != null) {
      iconWidget = Icon(item.icon, size: 16.0, color: fg);
      if (item.matchTextDirection && isRtl) {
        iconWidget = Transform.flip(flipX: true, child: iconWidget);
      }
    }

    return Semantics(
      button: true,
      enabled: item.enabled,
      label: item.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: item.enabled
            ? (_) {
                if (_activeIndex != index) {
                  setState(() => _activeIndex = index);
                }
              }
            : null,
        onExit: item.enabled
            ? (_) {
                if (_activeIndex == index) {
                  setState(() => _activeIndex = null);
                }
              }
            : null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: item.enabled ? () => _activate(item) : null,
          child: Container(
            height: V2SystemUi.contextMenuItemHeight,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 10.0),
            decoration: BoxDecoration(
              color: highlighted ? tokens.stateHover : Colors.transparent,
              borderRadius: BorderRadius.circular(V2Radius.xs),
            ),
            child: Row(
              children: [
                SizedBox.square(
                  dimension: 16.0,
                  child: iconWidget != null ? Center(child: iconWidget) : null,
                ),
                const SizedBox(width: 10.0),
                Expanded(
                  child: Text(
                    item.label,
                    style: tokens.typography.body.copyWith(
                      fontWeight: FontWeight.w600,
                      color: fg,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (item.shortcut != null && item.shortcut!.isNotEmpty) ...[
                  const SizedBox(width: V2Space.s3),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: Text(
                      item.shortcut!,
                      style: tokens.typography.caption.copyWith(
                        color: tokens.textTertiary,
                      ),
                    ),
                  ),
                ],
                if (item.trailing != null) ...[
                  const SizedBox(width: V2Space.s2),
                  item.trailing!,
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Shows a [V2Menu] anchored at [globalPosition], clamped inside the viewport.
Future<void> showV2Menu(
  BuildContext context, {
  required Offset globalPosition,
  required List<V2MenuEntry> entries,
  double minWidth = V2SystemUi.contextMenuMinWidth,
  double maxWidth = V2SystemUi.contextMenuMaxWidth,
}) {
  final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
  final textDirection = Directionality.of(context);
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: true,
    barrierLabel: '',
    barrierColor: Colors.transparent,
    transitionDuration: reduceMotion ? V2Motion.reduced : V2Motion.micro,
    pageBuilder: (menuContext, _, _) {
      final size = MediaQuery.sizeOf(menuContext);
      final isRtl = textDirection == TextDirection.rtl;
      final clampedTop =
          globalPosition.dy.clamp(8.0, (size.height - 60.0).clamp(8.0, size.height));
      final clampedX = isRtl
          ? (size.width - globalPosition.dx)
              .clamp(8.0, (size.width - minWidth - 8.0).clamp(8.0, size.width))
          : globalPosition.dx
              .clamp(8.0, (size.width - minWidth - 8.0).clamp(8.0, size.width));

      return Directionality(
        textDirection: textDirection,
        child: Stack(
          children: [
            PositionedDirectional(
              top: clampedTop,
              start: clampedX,
              child: Material(
                type: MaterialType.transparency,
                child: V2Menu(
                  entries: entries,
                  minWidth: minWidth,
                  maxWidth: maxWidth,
                  onClose: () => Navigator.of(menuContext).maybePop(),
                ),
              ),
            ),
          ],
        ),
      );
    },
    transitionBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: reduceMotion ? Curves.linear : V2Motion.decelerate,
      );
      return FadeTransition(opacity: curved, child: child);
    },
  );
}

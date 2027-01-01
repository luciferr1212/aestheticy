import 'package:flutter/material.dart';

import '../../features/shell/shell_destination.dart';
import '../../ui/common/shortcut_sensitive_control.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../components/v2_button.dart';
import '../components/v2_surface.dart';
import '../components/v2_tooltip.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_motion.dart';

/// Non-token sidebar layout constants sourced from `Home.dc.html`,
/// `SidebarCompact.dc.html`, and `stage6-02`/`stage6-15`.
const double kV2SidebarHeaderHeight = V2Layout.controlHeightLg;
const double kV2SidebarHeaderBottomGap = V2Space.s3;
const double kV2SidebarBrandMarkSize = V2Space.s5;
const double kV2SidebarBrandMarkRadius = V2Radius.xs;
const double kV2SidebarBrandGap = 10.0;
const double kV2SidebarItemGap = V2Space.s3;
const double kV2SidebarItemRowSpacing = 2.0;
const double kV2SidebarIconSize = 18.0;
const double kV2SidebarCompactDividerWidth = V2Space.s6;
const double kV2SidebarCompactDividerHeight = 1.0;
const double kV2SidebarCompactDividerMarginV = 10.0;
const double kV2SidebarSectionTopPadding = V2Space.s4;
const double kV2SidebarSectionBottomPadding = 6.0;
const double kV2SidebarFocusRingWidth = 2.0;
const double kV2SidebarDisabledOpacity = V2ComponentTokens.unavailableOpacity;
const double kV2SidebarCountHorizontalPadding = 6.0;
const double kV2SidebarCountVerticalPadding = 2.0;

/// Matte UI v2 navigation sidebar matching the legacy item list, order,
/// labels, and icons while applying `Home.dc.html` / `SidebarCompact.dc.html`
/// geometry and token styling.
class V2Sidebar extends StatelessWidget {
  /// Currently active shell destination.
  final ShellDestination currentDestination;

  /// Whether the sidebar renders in compact icon-only mode (`72 px`).
  final bool isCompact;

  /// Callback invoked when the user selects a destination.
  final ValueChanged<ShellDestination> onSelectDestination;

  /// Callback invoked when the user taps the collapse/expand toggle.
  final VoidCallback onToggleCompact;

  /// Optional callback for the Folders action (defaults to selecting
  /// [ShellDestination.folders]).
  final VoidCallback? onOpenFolders;

  /// Optional per-destination count badges shown when expanded.
  final Map<ShellDestination, int>? itemCounts;

  /// Creates a [V2Sidebar].
  const V2Sidebar({
    super.key,
    required this.currentDestination,
    required this.isCompact,
    required this.onSelectDestination,
    required this.onToggleCompact,
    this.onOpenFolders,
    this.itemCounts,
  });

  bool _isSelected(ShellDestination destination) {
    return switch (destination) {
      ShellDestination.albums =>
        currentDestination == ShellDestination.albums ||
            currentDestination == ShellDestination.albumDetail,
      ShellDestination.artists =>
        currentDestination == ShellDestination.artists ||
            currentDestination == ShellDestination.artistDetail,
      ShellDestination.playlists =>
        currentDestination == ShellDestination.playlists ||
            currentDestination == ShellDestination.playlistDetail ||
            currentDestination == ShellDestination.smartPlaylistDetail,
      ShellDestination.stats =>
        currentDestination == ShellDestination.stats ||
            currentDestination == ShellDestination.wrapped,
      _ => currentDestination == destination,
    };
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final width =
        isCompact ? V2Layout.sidebarCollapsed : V2Layout.sidebarWidth;

    return SizedBox(
      key: const Key('v2_sidebar_container'),
      width: width,
      child: V2Surface(
        kind: V2SurfaceKind.matte,
        elevation: V2SurfaceElevation.e3,
        borderRadius: V2Layout.sidebarCollapsedPanelRadius,
        backgroundColor: tokens.surface1,
        borderColor: tokens.borderSubtle,
        borderWidth: 1.0,
        padding: const EdgeInsetsDirectional.symmetric(
          vertical: V2Layout.sidebarCollapsedPanelPaddingV,
          horizontal: V2Layout.sidebarCollapsedPanelPaddingH,
        ),
        child: Column(
          crossAxisAlignment:
              isCompact ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
          children: [
            _V2SidebarHeader(
              isCompact: isCompact,
              onToggleCompact: onToggleCompact,
            ),
            const SizedBox(height: kV2SidebarHeaderBottomGap),
            Expanded(
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: isCompact
                      ? CrossAxisAlignment.center
                      : CrossAxisAlignment.stretch,
                  children: [
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_home'),
                      icon: Icons.home_outlined,
                      selectedIcon: Icons.home,
                      label: context.t('nav.home'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.home),
                      count: itemCounts?[ShellDestination.home],
                      onTap: () => onSelectDestination(ShellDestination.home),
                    ),
                    _V2SidebarSectionBreak(
                      label: context.t('nav.library'),
                      isCompact: isCompact,
                    ),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_albums'),
                      icon: Icons.album_outlined,
                      selectedIcon: Icons.album,
                      label: context.t('nav.albums'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.albums),
                      count: itemCounts?[ShellDestination.albums],
                      onTap: () =>
                          onSelectDestination(ShellDestination.albums),
                    ),
                    const SizedBox(height: kV2SidebarItemRowSpacing),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_artists'),
                      icon: Icons.person_outline,
                      selectedIcon: Icons.person,
                      label: context.t('nav.artists'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.artists),
                      count: itemCounts?[ShellDestination.artists],
                      onTap: () =>
                          onSelectDestination(ShellDestination.artists),
                    ),
                    const SizedBox(height: kV2SidebarItemRowSpacing),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_tracks'),
                      icon: Icons.music_note_outlined,
                      selectedIcon: Icons.music_note,
                      label: context.t('nav.tracks'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.tracks),
                      count: itemCounts?[ShellDestination.tracks],
                      onTap: () =>
                          onSelectDestination(ShellDestination.tracks),
                    ),
                    const SizedBox(height: kV2SidebarItemRowSpacing),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_stats'),
                      icon: Icons.insights_outlined,
                      selectedIcon: Icons.insights,
                      label: context.t('nav.stats'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.stats),
                      count: itemCounts?[ShellDestination.stats],
                      onTap: () => onSelectDestination(ShellDestination.stats),
                    ),
                    _V2SidebarSectionBreak(
                      label: context.t('nav.yours'),
                      isCompact: isCompact,
                    ),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_playlists'),
                      icon: Icons.queue_music_outlined,
                      selectedIcon: Icons.queue_music,
                      label: context.t('nav.playlists'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.playlists),
                      count: itemCounts?[ShellDestination.playlists],
                      onTap: () =>
                          onSelectDestination(ShellDestination.playlists),
                    ),
                    const SizedBox(height: kV2SidebarItemRowSpacing),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_favorites'),
                      icon: Icons.favorite_border,
                      selectedIcon: Icons.favorite,
                      label: context.t('nav.favorites'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.favorites),
                      count: itemCounts?[ShellDestination.favorites],
                      onTap: () =>
                          onSelectDestination(ShellDestination.favorites),
                    ),
                    const SizedBox(height: kV2SidebarItemRowSpacing),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_recent'),
                      icon: Icons.history,
                      selectedIcon: Icons.history_toggle_off,
                      label: context.t('nav.recent'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.recentlyPlayed),
                      count: itemCounts?[ShellDestination.recentlyPlayed],
                      onTap: () =>
                          onSelectDestination(ShellDestination.recentlyPlayed),
                    ),
                    _V2SidebarSectionBreak(
                      label: context.t('nav.tools'),
                      isCompact: isCompact,
                    ),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_audio_lab'),
                      icon: Icons.science_outlined,
                      selectedIcon: Icons.science,
                      label: context.t('nav.audioLab'),
                      isCompact: isCompact,
                      isSelected: _isSelected(ShellDestination.audioLab),
                      count: itemCounts?[ShellDestination.audioLab],
                      onTap: () =>
                          onSelectDestination(ShellDestination.audioLab),
                    ),
                    const SizedBox(height: kV2SidebarItemRowSpacing),
                    _V2SidebarItem(
                      key: const Key('v2_sidebar_last_fm'),
                      icon: Icons.graphic_eq,
                      label: context.t('nav.lastFm'),
                      isCompact: isCompact,
                      isSoon: true,
                      onTap: null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: V2Space.s2),
            _V2SidebarItem(
              key: const Key('v2_sidebar_folders'),
              icon: Icons.folder_outlined,
              selectedIcon: Icons.folder,
              label: context.t('nav.folders'),
              isCompact: isCompact,
              isSelected: _isSelected(ShellDestination.folders),
              count: itemCounts?[ShellDestination.folders],
              onTap: onOpenFolders ??
                  () => onSelectDestination(ShellDestination.folders),
            ),
            const SizedBox(height: kV2SidebarItemRowSpacing),
            _V2SidebarItem(
              key: const Key('v2_sidebar_settings'),
              icon: Icons.settings_outlined,
              selectedIcon: Icons.settings,
              label: context.t('nav.settings'),
              isCompact: isCompact,
              isSelected: _isSelected(ShellDestination.settings),
              count: itemCounts?[ShellDestination.settings],
              onTap: () => onSelectDestination(ShellDestination.settings),
            ),
          ],
        ),
      ),
    );
  }
}

class _V2SidebarHeader extends StatelessWidget {
  final bool isCompact;
  final VoidCallback onToggleCompact;

  const _V2SidebarHeader({
    required this.isCompact,
    required this.onToggleCompact,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final tooltipText = context.t('sidebar.toggleTooltip');

    if (isCompact) {
      return SizedBox(
        width: V2Layout.sidebarCollapsedItemWidth,
        height: kV2SidebarHeaderHeight,
        child: Center(
          child: V2Tooltip(
            message: tooltipText,
            child: V2Button.icon(
              key: const Key('v2_sidebar_toggle_compact'),
              icon: Icons.menu_outlined,
              semanticLabel: tooltipText,
              variant: V2ButtonVariant.ghost,
              size: V2ButtonSize.md,
              onPressed: onToggleCompact,
            ),
          ),
        ),
      );
    }

    return SizedBox(
      height: kV2SidebarHeaderHeight,
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: V2Space.s3,
          end: V2Space.s1,
        ),
        child: Row(
          children: [
            Container(
              width: kV2SidebarBrandMarkSize,
              height: kV2SidebarBrandMarkSize,
              decoration: BoxDecoration(
                color: tokens.accent,
                borderRadius: BorderRadius.circular(kV2SidebarBrandMarkRadius),
              ),
            ),
            const SizedBox(width: kV2SidebarBrandGap),
            Expanded(
              child: Text(
                context.t('app.name'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.typography.title.copyWith(
                  fontWeight: FontWeight.w800,
                  color: tokens.textPrimary,
                ),
              ),
            ),
            V2Tooltip(
              message: tooltipText,
              child: V2Button.icon(
                key: const Key('v2_sidebar_toggle_compact'),
                icon: Icons.menu_open_outlined,
                semanticLabel: tooltipText,
                variant: V2ButtonVariant.ghost,
                size: V2ButtonSize.md,
                onPressed: onToggleCompact,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _V2SidebarSectionBreak extends StatelessWidget {
  final String label;
  final bool isCompact;

  const _V2SidebarSectionBreak({
    required this.label,
    required this.isCompact,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    if (isCompact) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: kV2SidebarCompactDividerMarginV,
        ),
        child: SizedBox(
          width: kV2SidebarCompactDividerWidth,
          height: kV2SidebarCompactDividerHeight,
          child: ColoredBox(color: tokens.borderDefault),
        ),
      );
    }

    final displayLabel =
        tokens.typography.uppercaseOverline ? label.toUpperCase() : label;

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        V2Space.s3,
        kV2SidebarSectionTopPadding,
        V2Space.s3,
        kV2SidebarSectionBottomPadding,
      ),
      child: Text(
        displayLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tokens.typography.overline.copyWith(
          color: tokens.textTertiary,
        ),
      ),
    );
  }
}

class _V2SidebarItem extends StatefulWidget with ShortcutSensitiveControl {
  final IconData icon;
  final IconData? selectedIcon;
  final String label;
  final bool isCompact;
  final bool isSelected;
  final bool isSoon;
  final int? count;
  final VoidCallback? onTap;

  const _V2SidebarItem({
    super.key,
    required this.icon,
    this.selectedIcon,
    required this.label,
    required this.isCompact,
    this.isSelected = false,
    this.isSoon = false,
    this.count,
    required this.onTap,
  });

  @override
  State<_V2SidebarItem> createState() => _V2SidebarItemState();
}

class _V2SidebarItemState extends State<_V2SidebarItem> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;
  bool _pointerDownInProgress = false;
  bool _showKeyboardRing = false;

  bool get _isEnabled => widget.onTap != null && !widget.isSoon;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addHighlightModeListener(_handleHighlightModeChange);
  }

  @override
  void dispose() {
    FocusManager.instance
        .removeHighlightModeListener(_handleHighlightModeChange);
    super.dispose();
  }

  void _handleHighlightModeChange(FocusHighlightMode mode) {
    if (!_focused) return;
    final next =
        mode == FocusHighlightMode.traditional && !_pointerDownInProgress;
    if (next != _showKeyboardRing) {
      setState(() => _showKeyboardRing = next);
    }
  }

  void _handleFocusChange(bool hasFocus) {
    if (!_isEnabled && hasFocus) return;
    final isTraditional =
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    final nextRing = hasFocus && isTraditional && !_pointerDownInProgress;
    if (_focused != hasFocus || _showKeyboardRing != nextRing) {
      setState(() {
        _focused = hasFocus;
        _showKeyboardRing = nextRing;
        if (!hasFocus) {
          _pressed = false;
        }
      });
    }
  }

  void _handleActivate() {
    if (!_isEnabled) return;
    widget.onTap?.call();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final radius = BorderRadius.circular(V2Layout.sidebarCollapsedItemRadius);

    final effectiveIcon = (widget.isSelected && widget.selectedIcon != null)
        ? widget.selectedIcon!
        : widget.icon;

    final Color? fillColor;
    if (!_isEnabled) {
      fillColor = null;
    } else if (_pressed) {
      fillColor = tokens.statePressed;
    } else if (widget.isSelected) {
      fillColor = tokens.tintNavItemActive;
    } else if (_hovered || _focused) {
      fillColor = tokens.stateHover;
    } else {
      fillColor = null;
    }

    final Color iconColor;
    final Color textColor;
    if (!_isEnabled) {
      iconColor = tokens.textDisabled;
      textColor = tokens.textDisabled;
    } else if (widget.isSelected) {
      iconColor = tokens.accent;
      textColor = tokens.textPrimary;
    } else if (_hovered || _focused || _pressed) {
      iconColor = tokens.textPrimary;
      textColor = tokens.textPrimary;
    } else {
      iconColor = tokens.iconInactive;
      textColor = tokens.iconInactive;
    }

    final double targetScale;
    if (reduceMotion || !_isEnabled) {
      targetScale = 1.0;
    } else if (_pressed) {
      targetScale = V2Motion.pressScale;
    } else if (_focused) {
      targetScale = V2Motion.focusScale;
    } else {
      targetScale = 1.0;
    }

    final Widget content = widget.isCompact
        ? Center(
            child: Icon(
              effectiveIcon,
              size: kV2SidebarIconSize,
              color: iconColor,
            ),
          )
        : Row(
            children: [
              Icon(
                effectiveIcon,
                size: kV2SidebarIconSize,
                color: iconColor,
              ),
              const SizedBox(width: kV2SidebarItemGap),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.typography.bodyL.copyWith(
                    color: textColor,
                    fontWeight:
                        widget.isSelected ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ),
              if (widget.isSoon)
                Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: kV2SidebarCountHorizontalPadding,
                    vertical: kV2SidebarCountVerticalPadding,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.stateHover,
                    borderRadius: BorderRadius.circular(V2Radius.xs),
                  ),
                  child: Text(
                    context.t('common.soon'),
                    style: tokens.typography.caption.copyWith(
                      color: tokens.textTertiary,
                    ),
                  ),
                )
              else if (widget.count != null)
                Container(
                  padding: const EdgeInsetsDirectional.symmetric(
                    horizontal: kV2SidebarCountHorizontalPadding,
                    vertical: kV2SidebarCountVerticalPadding,
                  ),
                  decoration: BoxDecoration(
                    color: tokens.stateHover,
                    borderRadius: BorderRadius.circular(V2Radius.xs),
                  ),
                  child: Text(
                    localizeDigits(
                      '${widget.count}',
                      arabicIndic: context.usesArabicIndicDigits,
                    ),
                    style: tokens.typography.caption.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ),
            ],
          );

    Widget box = Container(
      width: widget.isCompact ? V2Layout.sidebarCollapsedItemWidth : null,
      height: V2Layout.sidebarCollapsedItemHeight,
      padding: widget.isCompact
          ? EdgeInsetsDirectional.zero
          : const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: radius,
        border: _showKeyboardRing
            ? Border.all(
                color: tokens.stateFocusRing,
                width: kV2SidebarFocusRingWidth,
              )
            : widget.isSelected
                ? Border(
                    top: BorderSide(color: tokens.borderInsetLight, width: 1.0),
                  )
                : null,
      ),
      child: content,
    );

    if (!_isEnabled) {
      box = Opacity(opacity: kV2SidebarDisabledOpacity, child: box);
    }

    if (!reduceMotion && _isEnabled) {
      box = AnimatedScale(
        scale: targetScale,
        duration: V2Motion.press,
        curve: V2Motion.standard,
        child: box,
      );
    }

    Widget interactive = Semantics(
      button: true,
      enabled: _isEnabled,
      selected: widget.isSelected,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: _isEnabled ? (_) => setState(() => _hovered = true) : null,
        onExit: _isEnabled
            ? (_) => setState(() {
                  _hovered = false;
                  _pressed = false;
                })
            : null,
        child: FocusableActionDetector(
          enabled: _isEnabled,
          onFocusChange: _handleFocusChange,
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                _handleActivate();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                _handleActivate();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: _isEnabled
                ? (_) => setState(() {
                      _pointerDownInProgress = true;
                      _pressed = true;
                    })
                : null,
            onTapUp: _isEnabled
                ? (_) => setState(() {
                      _pointerDownInProgress = false;
                      _pressed = false;
                    })
                : null,
            onTapCancel: _isEnabled
                ? () => setState(() {
                      _pointerDownInProgress = false;
                      _pressed = false;
                    })
                : null,
            onTap: _isEnabled ? _handleActivate : null,
            child: box,
          ),
        ),
      ),
    );

    if (widget.isCompact) {
      interactive = V2Tooltip(
        message: widget.label,
        child: interactive,
      );
    }

    return interactive;
  }
}

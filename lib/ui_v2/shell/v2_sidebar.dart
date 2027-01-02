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

/// Non-token sidebar layout constants sourced from `Home.dc.html` (`.nav-sec`
/// `padding: 20px 12px 8px`), `SidebarCompact.dc.html`, and
/// `stage6-02`/`stage6-15`.
const double kV2SidebarHeaderHeight = V2Layout.controlHeightLg;
const double kV2SidebarHeaderBottomGap = V2Space.s3;
const double kV2SidebarHeaderBottomGapCompact = V2Space.s2;
const double kV2SidebarBrandMarkSize = V2Space.s5;
const double kV2SidebarBrandMarkRadius = V2Radius.xs;
const double kV2SidebarBrandGap = 10.0;
const double kV2SidebarItemGap = V2Space.s3;
const double kV2SidebarItemRowSpacing = 2.0;
const double kV2SidebarIconSize = 18.0;
const double kV2SidebarCompactDividerWidth = V2Space.s6;
const double kV2SidebarCompactDividerHeight = 1.0;
const double kV2SidebarCompactDividerMarginV = 10.0;
const double kV2SidebarCompactDividerMarginVShort = 6.0;
const double kV2SidebarSectionTopPadding = 20.0;
const double kV2SidebarSectionBottomPadding = 8.0;
const double kV2SidebarSectionTopPaddingCompact = V2Space.s3;
const double kV2SidebarSectionBottomPaddingCompact = V2Space.s1;
const double kV2SidebarCompactMaxHeightThreshold = 600.0;
const double kV2SidebarBottomFadeHeight = V2Space.s6;
const double kV2SidebarScrollBottomPadding = V2Space.s6;
const double kV2SidebarDisabledOpacity = V2ComponentTokens.unavailableOpacity;
const double kV2SidebarCountHorizontalPadding = 6.0;
const double kV2SidebarCountVerticalPadding = 2.0;

class _V2SidebarNavEntry {
  final Key key;
  final ShellDestination? destination;
  final IconData icon;
  final IconData? selectedIcon;
  final String labelKey;
  final bool isSoon;

  const _V2SidebarNavEntry({
    required this.key,
    required this.destination,
    required this.icon,
    this.selectedIcon,
    required this.labelKey,
    this.isSoon = false,
  });
}

class _V2SidebarNavSection {
  final String id;
  final String labelKey;
  final List<_V2SidebarNavEntry> entries;

  const _V2SidebarNavSection({
    required this.id,
    required this.labelKey,
    required this.entries,
  });
}

/// Shared declarative navigation sections used identically by expanded (`240`)
/// and compact (`72`) sidebar modes so order, grouping, and dividers never
/// diverge from the legacy sidebar (`lib/ui/shell/sidebar.dart`).
const List<_V2SidebarNavSection> _kSidebarSections = [
  _V2SidebarNavSection(
    id: 'library',
    labelKey: 'nav.library',
    entries: [
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_albums'),
        destination: ShellDestination.albums,
        icon: Icons.album_outlined,
        selectedIcon: Icons.album,
        labelKey: 'nav.albums',
      ),
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_artists'),
        destination: ShellDestination.artists,
        icon: Icons.person_outline,
        selectedIcon: Icons.person,
        labelKey: 'nav.artists',
      ),
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_tracks'),
        destination: ShellDestination.tracks,
        icon: Icons.music_note_outlined,
        selectedIcon: Icons.music_note,
        labelKey: 'nav.tracks',
      ),
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_stats'),
        destination: ShellDestination.stats,
        icon: Icons.insights_outlined,
        selectedIcon: Icons.insights,
        labelKey: 'nav.stats',
      ),
    ],
  ),
  _V2SidebarNavSection(
    id: 'yours',
    labelKey: 'nav.yours',
    entries: [
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_playlists'),
        destination: ShellDestination.playlists,
        icon: Icons.queue_music_outlined,
        selectedIcon: Icons.queue_music,
        labelKey: 'nav.playlists',
      ),
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_favorites'),
        destination: ShellDestination.favorites,
        icon: Icons.favorite_border,
        selectedIcon: Icons.favorite,
        labelKey: 'nav.favorites',
      ),
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_recent'),
        destination: ShellDestination.recentlyPlayed,
        icon: Icons.history,
        selectedIcon: Icons.history_toggle_off,
        labelKey: 'nav.recent',
      ),
    ],
  ),
  _V2SidebarNavSection(
    id: 'tools',
    labelKey: 'nav.tools',
    entries: [
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_audio_lab'),
        destination: ShellDestination.audioLab,
        icon: Icons.science_outlined,
        selectedIcon: Icons.science,
        labelKey: 'nav.audioLab',
      ),
      _V2SidebarNavEntry(
        key: Key('v2_sidebar_last_fm'),
        destination: null,
        icon: Icons.graphic_eq,
        labelKey: 'nav.lastFm',
        isSoon: true,
      ),
    ],
  ),
];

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
        child: LayoutBuilder(
          builder: (context, constraints) {
            final useCompactSpacing =
                constraints.maxHeight < kV2SidebarCompactMaxHeightThreshold;
            final headerBottomGap = useCompactSpacing
                ? kV2SidebarHeaderBottomGapCompact
                : kV2SidebarHeaderBottomGap;
            final sectionTopPadding = useCompactSpacing
                ? kV2SidebarSectionTopPaddingCompact
                : kV2SidebarSectionTopPadding;
            final sectionBottomPadding = useCompactSpacing
                ? kV2SidebarSectionBottomPaddingCompact
                : kV2SidebarSectionBottomPadding;
            final compactDividerMarginV = useCompactSpacing
                ? kV2SidebarCompactDividerMarginVShort
                : kV2SidebarCompactDividerMarginV;

            return Column(
              crossAxisAlignment: isCompact
                  ? CrossAxisAlignment.center
                  : CrossAxisAlignment.stretch,
              children: [
                // Brand + Home stay pinned at the top.
                _V2SidebarHeader(
                  isCompact: isCompact,
                  onToggleCompact: onToggleCompact,
                ),
                SizedBox(height: headerBottomGap),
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
                // Scrollable middle navigation list with subtle bottom fade.
                Expanded(
                  child: Stack(
                    children: [
                      SingleChildScrollView(
                        key: const Key('v2_sidebar_scroll'),
                        padding: const EdgeInsetsDirectional.only(
                          bottom: kV2SidebarScrollBottomPadding,
                        ),
                        child: Column(
                          crossAxisAlignment: isCompact
                              ? CrossAxisAlignment.center
                              : CrossAxisAlignment.stretch,
                          children: [
                            for (final section in _kSidebarSections)
                              _V2SidebarSection(
                                key: ValueKey('v2_sidebar_section_${section.id}'),
                                label: context.t(section.labelKey),
                                isCompact: isCompact,
                                sectionTopPadding: sectionTopPadding,
                                sectionBottomPadding: sectionBottomPadding,
                                compactDividerMarginV: compactDividerMarginV,
                                items: [
                                  for (final entry in section.entries)
                                    _V2SidebarItem(
                                      key: entry.key,
                                      icon: entry.icon,
                                      selectedIcon: entry.selectedIcon,
                                      label: context.t(entry.labelKey),
                                      isCompact: isCompact,
                                      isSelected: entry.destination != null &&
                                          _isSelected(entry.destination!),
                                      isSoon: entry.isSoon,
                                      count: (entry.destination != null &&
                                              itemCounts != null)
                                          ? itemCounts![entry.destination!]
                                          : null,
                                      onTap: entry.destination != null
                                          ? () => onSelectDestination(
                                                entry.destination!,
                                              )
                                          : null,
                                    ),
                                ],
                              ),
                          ],
                        ),
                      ),
                      Positioned(
                        left: 0.0,
                        right: 0.0,
                        bottom: 0.0,
                        height: kV2SidebarBottomFadeHeight,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            key: const Key('v2_sidebar_bottom_fade'),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  tokens.surface1,
                                  tokens.surface1.withValues(alpha: 0.0),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Folders & Settings stay pinned at the bottom (matching legacy
                // sidebar bottom actions).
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
            );
          },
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

class _V2SidebarSection extends StatelessWidget {
  final String label;
  final bool isCompact;
  final double sectionTopPadding;
  final double sectionBottomPadding;
  final double compactDividerMarginV;
  final List<Widget> items;

  const _V2SidebarSection({
    super.key,
    required this.label,
    required this.isCompact,
    required this.sectionTopPadding,
    required this.sectionBottomPadding,
    required this.compactDividerMarginV,
    required this.items,
  });

  @override
  Widget build(BuildContext context) {
    // A section header/divider is never rendered without its items.
    if (items.isEmpty) return const SizedBox.shrink();

    final tokens = V2ThemeTokens.of(context);
    final Widget breakWidget;
    if (isCompact) {
      breakWidget = Padding(
        padding: EdgeInsets.symmetric(vertical: compactDividerMarginV),
        child: SizedBox(
          width: kV2SidebarCompactDividerWidth,
          height: kV2SidebarCompactDividerHeight,
          child: ColoredBox(color: tokens.borderDefault),
        ),
      );
    } else {
      final displayLabel =
          tokens.typography.uppercaseOverline ? label.toUpperCase() : label;
      breakWidget = Padding(
        padding: EdgeInsetsDirectional.fromSTEB(
          V2Space.s3,
          sectionTopPadding,
          V2Space.s3,
          sectionBottomPadding,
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

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment:
          isCompact ? CrossAxisAlignment.center : CrossAxisAlignment.stretch,
      children: [
        breakWidget,
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) const SizedBox(height: kV2SidebarItemRowSpacing),
          items[i],
        ],
      ],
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

  bool get _isEnabled => widget.onTap != null && !widget.isSoon;

  void _handleFocusChange(bool hasFocus) {
    if (!_isEnabled && hasFocus) return;
    if (_focused != hasFocus) {
      setState(() {
        _focused = hasFocus;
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
    final (focusShadow, focusRim) = resolveV2FocusInnerColors(tokens);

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

    final showFocusInner = _isEnabled && _focused;
    final topHighlight =
        (widget.isSelected && tokens.brightness != Brightness.light)
            ? tokens.borderInsetLight
            : null;

    Widget box = Container(
      width: widget.isCompact ? V2Layout.sidebarCollapsedItemWidth : null,
      height: V2Layout.sidebarCollapsedItemHeight,
      decoration: BoxDecoration(
        color: fillColor,
        borderRadius: radius,
      ),
      child: CustomPaint(
        foregroundPainter: (showFocusInner || topHighlight != null)
            ? V2ButtonChromePainter(
                radius: V2Layout.sidebarCollapsedItemRadius,
                topHighlight: topHighlight,
                showFocusInnerShadow: showFocusInner,
                focusShadowColor: focusShadow,
                focusInnerBorderColor: focusRim,
              )
            : null,
        child: Padding(
          padding: widget.isCompact
              ? EdgeInsetsDirectional.zero
              : const EdgeInsetsDirectional.symmetric(horizontal: V2Space.s3),
          child: content,
        ),
      ),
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
            onTapDown:
                _isEnabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp:
                _isEnabled ? (_) => setState(() => _pressed = false) : null,
            onTapCancel:
                _isEnabled ? () => setState(() => _pressed = false) : null,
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

import 'package:flutter/material.dart';

import '../../../features/library/tracks/tracks_models.dart';
import '../../../ui/common/shortcut_sensitive_control.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../components/v2_button.dart';
import '../../components/v2_inputs.dart';
import '../../components/v2_menu.dart';
import '../../components/v2_tooltip.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';

/// Non-token spacing constants sourced from `Tracks.dc.html`,
/// `Favourites.dc.html`, `Library.dc.html`, and `stage6-03-library-spec.md`.
const double kV2LibraryHeaderTopPadding = 20.0;
const double kV2LibraryHeaderActionsBottomPad = 6.0;
const double kV2LibraryToolbarTopGap = V2Space.s6;
const double kV2LibrarySelectionBarHeight = V2Layout.controlHeightLg;
const double kV2LibrarySelectionBarStartPad = 14.0;
const double kV2LibrarySortChipHeight = V2Layout.controlHeightSm;
const double kV2LibrarySortChipRadius = 14.0;
const double kV2LibrarySortDirectionWidth = V2Layout.controlHeightMd;
const double kV2LibrarySearchFieldWidth = 240.0;
const double kV2LibraryNarrowHeaderBreakpoint = 520.0;

/// Formats a total library duration matching `Tracks.dc.html` (`13 d 4 h`) and
/// `Favourites.dc.html` (`21 h`) with localized `AppStrings` templates and
/// Arabic-Indic digits when active.
String formatV2LibraryTotalDuration(BuildContext context, int totalDurationMs) {
  if (totalDurationMs <= 0) return '';
  final totalMinutes = totalDurationMs ~/ 60000;
  final totalHours = totalMinutes ~/ 60;
  final days = totalHours ~/ 24;
  final remHours = totalHours % 24;
  final remMinutes = totalMinutes % 60;

  if (days > 0) {
    return context.t(
      'tracks.durationDaysHours',
      args: {
        'days': context.formatCountLocalized(days),
        'hours': context.formatCountLocalized(remHours),
      },
    );
  }
  if (totalHours > 0 && remMinutes > 0) {
    return context.t(
      'tracks.durationHoursMinutes',
      args: {
        'hours': context.formatCountLocalized(totalHours),
        'minutes': context.formatCountLocalized(remMinutes),
      },
    );
  }
  if (totalHours > 0) {
    return context.t(
      'tracks.durationHoursOnly',
      args: {'hours': context.formatCountLocalized(totalHours)},
    );
  }
  final effectiveMins = totalMinutes > 0 ? totalMinutes : 1;
  return context.t(
    'tracks.durationMinutesOnly',
    args: {'minutes': context.formatCountLocalized(effectiveMins)},
  );
}

/// Shared UI v2 library page header (`Tracks.dc.html`, `Favourites.dc.html`,
/// `Library.dc.html`, `stage6-03` §Common page header).
class V2LibraryHeader extends StatelessWidget {
  /// Localized overline eyebrow (e.g. `LIBRARY` or `YOURS`).
  final String eyebrow;

  /// Localized display heading (e.g. `Tracks` or `Favourites`).
  final String title;

  /// Localized subtitle / meta line (e.g. `4,812 tracks · 13 d 4 h`).
  final String meta;

  /// Whether Play all / Shuffle buttons are shown and enabled.
  final bool showActions;

  /// Play all callback (`null` disables the button).
  final VoidCallback? onPlayAll;

  /// Shuffle callback (`null` disables the button).
  final VoidCallback? onShuffle;

  /// Optional widget keys for the Play all and Shuffle buttons.
  final Key? playAllKey;
  final Key? shuffleKey;

  /// Creates a [V2LibraryHeader].
  const V2LibraryHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.meta,
    this.showActions = true,
    this.onPlayAll,
    this.onShuffle,
    this.playAllKey,
    this.shuffleKey,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final displayEyebrow =
        tokens.typography.uppercaseOverline ? eyebrow.toUpperCase() : eyebrow;

    final titleBlock = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          displayEyebrow,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.overline.copyWith(
            fontSize: 12.0,
            color: tokens.textTertiary,
          ),
        ),
        const SizedBox(height: V2Space.s2),
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.display.copyWith(
            color: tokens.textPrimary,
          ),
        ),
        const SizedBox(height: 2.0),
        Text(
          meta,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.bodyL.copyWith(
            color: tokens.textSecondary,
          ),
        ),
      ],
    );

    final actionsWidget = showActions
        ? Padding(
            padding: const EdgeInsetsDirectional.only(
              bottom: kV2LibraryHeaderActionsBottomPad,
            ),
            child: Wrap(
              spacing: V2Space.s2,
              runSpacing: V2Space.s2,
              children: [
                V2Button(
                  key: playAllKey,
                  label: context.t('tracks.playAll'),
                  icon: Icons.play_arrow_rounded,
                  variant: V2ButtonVariant.primary,
                  size: V2ButtonSize.lg,
                  onPressed: onPlayAll,
                ),
                V2Button(
                  key: shuffleKey,
                  label: context.t('common.shuffle'),
                  icon: Icons.shuffle_rounded,
                  variant: V2ButtonVariant.secondary,
                  size: V2ButtonSize.lg,
                  onPressed: onShuffle,
                ),
              ],
            ),
          )
        : null;

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2LibraryHeaderTopPadding),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (actionsWidget == null) return titleBlock;
          if (constraints.maxWidth < kV2LibraryNarrowHeaderBreakpoint) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                titleBlock,
                const SizedBox(height: V2Space.s3),
                actionsWidget,
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(child: titleBlock),
              const SizedBox(width: V2Space.s4),
              actionsWidget,
            ],
          );
        },
      ),
    );
  }
}

/// Library sort toolbar (`Favourites.dc.html`, `Library.dc.html`,
/// `LibraryLight.dc.html`, `stage6-03`): optional in-view filter field on the
/// leading edge and Sort label + `V2Menu` sort chip + direction button on the
/// trailing edge.
class V2LibrarySortToolbar extends StatelessWidget {
  /// Optional leading widget (e.g. in-view track filter field on Tracks).
  final Widget? leading;

  /// Available sort options.
  final List<TrackSortField> sortOptions;

  /// Currently active sort field.
  final TrackSortField currentSort;

  /// Whether sort order is reversed.
  final bool sortReversed;

  /// Called when user picks a sort option from the `V2Menu`.
  final ValueChanged<TrackSortField> onSortFieldChanged;

  /// Called when user toggles sort direction.
  final VoidCallback onToggleSortDirection;

  /// Optional widget keys for tests.
  final Key? sortButtonKey;
  final Key? directionButtonKey;

  /// Creates a [V2LibrarySortToolbar].
  const V2LibrarySortToolbar({
    super.key,
    this.leading,
    required this.sortOptions,
    required this.currentSort,
    required this.sortReversed,
    required this.onSortFieldChanged,
    required this.onToggleSortDirection,
    this.sortButtonKey,
    this.directionButtonKey,
  });

  void _openSortMenu(BuildContext context, BuildContext anchorContext) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    final origin = box != null
        ? box.localToGlobal(Offset(0.0, box.size.height + V2Space.s1))
        : Offset.zero;
    final tokens = V2ThemeTokens.of(context);

    showV2Menu(
      context,
      globalPosition: origin,
      entries: [
        for (final field in sortOptions)
          V2MenuItem(
            label: context.t(field.labelKey),
            icon: field == currentSort ? Icons.check_rounded : null,
            trailing: field == currentSort
                ? Icon(
                    Icons.circle,
                    size: 6.0,
                    color: tokens.accent,
                  )
                : null,
            onSelected: () => onSortFieldChanged(field),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final dirTooltip = sortReversed
        ? context.t('common.sortDescending')
        : context.t('common.sortAscending');

    final sortControls = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          context.t('common.sort'),
          style: tokens.typography.bodyS.copyWith(
            fontWeight: FontWeight.w600,
            color: tokens.textSecondary,
          ),
        ),
        const SizedBox(width: V2Space.s2),
        Builder(
          builder: (anchorContext) => _V2SortChipTrigger(
            key: sortButtonKey ?? const Key('v2_library_sort_button'),
            label: context.t(currentSort.labelKey),
            onPressed: () => _openSortMenu(context, anchorContext),
          ),
        ),
        const SizedBox(width: V2Space.s2),
        V2Tooltip(
          message: dirTooltip,
          child: _V2SortDirectionTrigger(
            key: directionButtonKey ??
                const Key('v2_library_sort_direction_button'),
            reversed: sortReversed,
            semanticLabel: dirTooltip,
            onPressed: onToggleSortDirection,
          ),
        ),
      ],
    );

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2LibraryToolbarTopGap),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (leading == null) {
            return Align(
              alignment: AlignmentDirectional.centerEnd,
              child: sortControls,
            );
          }
          if (constraints.maxWidth < kV2LibraryNarrowHeaderBreakpoint) {
            return Wrap(
              spacing: V2Space.s2,
              runSpacing: V2Space.s2,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                leading!,
                sortControls,
              ],
            );
          }
          return Row(
            children: [
              leading!,
              const Spacer(),
              sortControls,
            ],
          );
        },
      ),
    );
  }
}

/// Multi-selection action bar replacing the toolbar when 1+ tracks are selected
/// (`Tracks.dc.html`, `stage6-03` §4: height `40`, radius `10`, sand 12% fill,
/// 1 px sand 25% edge).
class V2TrackSelectionBar extends StatelessWidget {
  /// Number of selected tracks.
  final int selectedCount;

  /// Whether Play next / Add to queue / Add to playlist are enabled (at least
  /// one selected track is playable).
  final bool hasPlayableSelection;

  /// Whether collections (playlists & favourites) are available.
  final bool hasCollections;

  /// Action callbacks.
  final VoidCallback onPlayNext;
  final VoidCallback onAddToQueue;
  final void Function(BuildContext anchorContext)? onAddToPlaylist;
  final VoidCallback? onToggleFavorite;
  final VoidCallback onClearSelection;

  /// Creates a [V2TrackSelectionBar].
  const V2TrackSelectionBar({
    super.key,
    required this.selectedCount,
    required this.hasPlayableSelection,
    required this.hasCollections,
    required this.onPlayNext,
    required this.onAddToQueue,
    this.onAddToPlaylist,
    this.onToggleFavorite,
    required this.onClearSelection,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final countText = context.t(
      'tracks.selectedCount',
      args: {'count': context.formatCountLocalized(selectedCount)},
    );

    return Padding(
      padding: const EdgeInsetsDirectional.only(top: kV2LibraryToolbarTopGap),
      child: Container(
        key: const Key('v2_track_selection_bar'),
        height: kV2LibrarySelectionBarHeight,
        padding: const EdgeInsetsDirectional.fromSTEB(
          kV2LibrarySelectionBarStartPad,
          0.0,
          V2Space.s2,
          0.0,
        ),
        decoration: BoxDecoration(
          color: tokens.tintSelectedRow,
          borderRadius: BorderRadius.circular(V2Radius.controlLarge),
          border: Border.all(
            color: tokens.tintSelectedRowRing,
            width: 1.0,
          ),
        ),
        child: Row(
          children: [
            Text(
              countText,
              maxLines: 1,
              softWrap: false,
              style: tokens.typography.body.copyWith(
                fontWeight: FontWeight.w700,
                color: tokens.textPrimary,
              ),
            ),
            const SizedBox(width: V2Space.s3),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                reverse: false,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    V2Button(
                      key: const Key('v2_selection_play_next'),
                      label: context.t('menu.playNext'),
                      icon: Icons.play_arrow_rounded,
                      variant: V2ButtonVariant.ghost,
                      size: V2ButtonSize.md,
                      onPressed: hasPlayableSelection ? onPlayNext : null,
                    ),
                    V2Button(
                      key: const Key('v2_selection_add_to_queue'),
                      label: context.t('menu.addToQueue'),
                      variant: V2ButtonVariant.ghost,
                      size: V2ButtonSize.md,
                      onPressed: hasPlayableSelection ? onAddToQueue : null,
                    ),
                    if (hasCollections && onAddToPlaylist != null)
                      Builder(
                        builder: (anchorContext) => V2Button(
                          key: const Key('v2_selection_add_to_playlist'),
                          label: context.t('menu.addToPlaylist'),
                          icon: Icons.playlist_add_rounded,
                          variant: V2ButtonVariant.ghost,
                          size: V2ButtonSize.md,
                          onPressed: hasPlayableSelection
                              ? () => onAddToPlaylist!(anchorContext)
                              : null,
                        ),
                      ),
                    if (hasCollections && onToggleFavorite != null)
                      V2Button.icon(
                        key: const Key('v2_selection_favorite'),
                        icon: Icons.favorite_border_rounded,
                        semanticLabel: context.t('menu.addToFavorites'),
                        tooltip: context.t('menu.addToFavorites'),
                        variant: V2ButtonVariant.ghost,
                        size: V2ButtonSize.md,
                        onPressed: onToggleFavorite,
                      ),
                  ],
                ),
              ),
            ),
            V2Button.icon(
              key: const Key('v2_selection_clear'),
              icon: Icons.close_rounded,
              semanticLabel: context.t('common.close'),
              tooltip: context.t('common.close'),
              variant: V2ButtonVariant.ghost,
              size: V2ButtonSize.md,
              onPressed: onClearSelection,
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip-style sort trigger (`Library.dc.html` / `Favourites.dc.html`: height
/// `28`, radius `14`, `surface2` fill, `borderDefault` 1 px edge, 14 chevron).
class _V2SortChipTrigger extends StatefulWidget with ShortcutSensitiveControl {
  final String label;
  final VoidCallback onPressed;

  const _V2SortChipTrigger({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  State<_V2SortChipTrigger> createState() => _V2SortChipTriggerState();
}

class _V2SortChipTriggerState extends State<_V2SortChipTrigger> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final (focusShadow, focusRim) = resolveV2FocusInnerColors(tokens);
    final Color fill = _pressed
        ? Color.alphaBlend(tokens.statePressed, tokens.surface2)
        : (_hovered || _focused)
            ? Color.alphaBlend(tokens.stateHover, tokens.surface2)
            : tokens.surface2;

    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: FocusableActionDetector(
          onFocusChange: (f) => setState(() => _focused = f),
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onPressed();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                widget.onPressed();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onPressed,
            child: AnimatedScale(
              scale: _pressed
                  ? tokens.pressScale
                  : (_focused ? tokens.focusScale : 1.0),
              duration: tokens.durationMicro,
              curve: tokens.curveStandard,
              child: Container(
                height: kV2LibrarySortChipHeight,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(kV2LibrarySortChipRadius),
                ),
                child: CustomPaint(
                  foregroundPainter: V2ButtonChromePainter(
                    radius: kV2LibrarySortChipRadius,
                    borderColor: tokens.borderDefault,
                    borderWidth: 1.0,
                    showFocusInnerShadow: _focused,
                    focusShadowColor: focusShadow,
                    focusInnerBorderColor: focusRim,
                  ),
                  child: Padding(
                    padding: const EdgeInsetsDirectional.symmetric(
                      horizontal: V2Space.s3,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.label,
                          maxLines: 1,
                          softWrap: false,
                          style: tokens.typography.bodyS.copyWith(
                            fontWeight: FontWeight.w600,
                            color: tokens.textPrimary,
                          ),
                        ),
                        const SizedBox(width: V2Space.s1),
                        Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 14.0,
                          color: tokens.textSecondary,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sort direction square-rounded button (`Library.dc.html` / `Favourites.dc.html`:
/// `32×28`, radius `8`, `surface2` fill, `borderDefault` 1 px edge, 16 icon).
class _V2SortDirectionTrigger extends StatefulWidget
    with ShortcutSensitiveControl {
  final bool reversed;
  final String semanticLabel;
  final VoidCallback onPressed;

  const _V2SortDirectionTrigger({
    super.key,
    required this.reversed,
    required this.semanticLabel,
    required this.onPressed,
  });

  @override
  State<_V2SortDirectionTrigger> createState() =>
      _V2SortDirectionTriggerState();
}

class _V2SortDirectionTriggerState extends State<_V2SortDirectionTrigger> {
  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final (focusShadow, focusRim) = resolveV2FocusInnerColors(tokens);
    final Color fill = _pressed
        ? Color.alphaBlend(tokens.statePressed, tokens.surface2)
        : (_hovered || _focused)
            ? Color.alphaBlend(tokens.stateHover, tokens.surface2)
            : tokens.surface2;

    return Semantics(
      button: true,
      label: widget.semanticLabel,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() {
          _hovered = false;
          _pressed = false;
        }),
        child: FocusableActionDetector(
          onFocusChange: (f) => setState(() => _focused = f),
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onPressed();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                widget.onPressed();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => setState(() => _pressed = true),
            onTapUp: (_) => setState(() => _pressed = false),
            onTapCancel: () => setState(() => _pressed = false),
            onTap: widget.onPressed,
            child: AnimatedScale(
              scale: _pressed
                  ? tokens.pressScale
                  : (_focused ? tokens.focusScale : 1.0),
              duration: tokens.durationMicro,
              curve: tokens.curveStandard,
              child: Container(
                width: kV2LibrarySortDirectionWidth,
                height: kV2LibrarySortChipHeight,
                decoration: BoxDecoration(
                  color: fill,
                  borderRadius: BorderRadius.circular(V2Radius.control),
                ),
                child: CustomPaint(
                  foregroundPainter: V2ButtonChromePainter(
                    radius: V2Radius.control,
                    borderColor: tokens.borderDefault,
                    borderWidth: 1.0,
                    showFocusInnerShadow: _focused,
                    focusShadowColor: focusShadow,
                    focusInnerBorderColor: focusRim,
                  ),
                  child: Center(
                    child: Icon(
                      widget.reversed
                          ? Icons.arrow_downward_rounded
                          : Icons.arrow_upward_rounded,
                      size: 16.0,
                      color: tokens.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Compact recessed filter field used on library screens.
class V2LibraryFilterField extends StatefulWidget {
  /// Current query text.
  final String query;

  /// Called when the user types or clears the query.
  final ValueChanged<String> onChanged;

  /// Optional custom hint text (defaults to `tracks.filterHint`).
  final String? hintText;

  /// Optional key for the underlying [V2TextField].
  final Key? fieldKey;

  /// Optional key for the clear button.
  final Key? clearKey;

  /// Creates a [V2LibraryFilterField].
  const V2LibraryFilterField({
    super.key,
    required this.query,
    required this.onChanged,
    this.hintText,
    this.fieldKey,
    this.clearKey,
  });

  @override
  State<V2LibraryFilterField> createState() => _V2LibraryFilterFieldState();
}

class _V2LibraryFilterFieldState extends State<V2LibraryFilterField> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.query);
  }

  @override
  void didUpdateWidget(covariant V2LibraryFilterField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.query != oldWidget.query &&
        widget.query != _controller.text.trim()) {
      _controller.text = widget.query;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          width: kV2LibrarySearchFieldWidth,
          child: Material(
            type: MaterialType.transparency,
            child: V2TextField(
              key: widget.fieldKey ?? const Key('v2_tracks_filter_field'),
              controller: _controller,
              height: 32.0,
              hintText: widget.hintText ?? context.t('tracks.filterHint'),
              leading: Icon(
                Icons.search_rounded,
                size: 16.0,
                color: tokens.textTertiary,
              ),
              onChanged: (val) {
                setState(() {});
                widget.onChanged(val);
              },
            ),
          ),
        ),
        if (_controller.text.isNotEmpty) ...[
          const SizedBox(width: V2Space.s1),
          V2Button.icon(
            key: widget.clearKey ?? const Key('v2_tracks_filter_clear'),
            icon: Icons.close_rounded,
            semanticLabel: context.t('common.clear'),
            variant: V2ButtonVariant.ghost,
            size: V2ButtonSize.sm,
            onPressed: () {
              _controller.clear();
              setState(() {});
              widget.onChanged('');
            },
          ),
        ],
      ],
    );
  }
}

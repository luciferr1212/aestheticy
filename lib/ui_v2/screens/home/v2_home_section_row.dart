import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../features/home/home_presentation_state.dart';
import '../../../features/smart_playlists/smart_playlist_models.dart';
import '../../../ui/artist_names/artist_name_scope.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../components/v2_album_card.dart';
import '../../components/v2_artist_card.dart';
import '../../components/v2_playlist_card.dart';
import '../../patterns/v2_empty_error.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';

/// Section header height from `Home.dc.html` (`height: 28px`).
const double kV2HomeSectionHeaderHeight = 28.0;

/// Section title font size from `Home.dc.html` (`18px`, `w700` — not a direct
/// `V2TypeScale` entry; layered onto `tokens.typography.headline`).
const double kV2HomeSectionTitleSize = 18.0;

/// Gap between section header and card row (`Home.dc.html`: `margin-top: 14px`).
const double kV2HomeSectionHeaderToRowGap = 14.0;

/// Type mark chip size on Jump back in covers (`Home.dc.html`: `24×24`, `radius 7`).
const double kV2HomeTypeMarkSize = 24.0;

/// Type mark chip radius on Jump back in covers (`Home.dc.html`: `border-radius: 7px`).
const double kV2HomeTypeMarkRadius = 7.0;

/// Type mark icon size (`Home.dc.html`: `14px`).
const double kV2HomeTypeMarkIconSize = 14.0;

/// Computes the responsive card width for a Home row using the `stage6-02`
/// column rule (`columns = clamp(floor((W + 20) / 170), 3, 6)`, gap `20`).
double computeV2HomeCardWidth(double availableWidth) {
  if (!availableWidth.isFinite || availableWidth <= 0) {
    return V2Layout.gridMinCardWidth;
  }
  const gap = V2Layout.gridColumnsGap;
  const stride = V2Layout.gridMinCardWidth + gap;
  final columns = ((availableWidth + gap) ~/ stride).clamp(
    V2Layout.gridColumnsMin,
    V2Layout.gridColumnsMax,
  );
  final computed = (availableWidth - gap * (columns - 1)) / columns;
  return math.max(120.0, computed);
}

/// Horizontally scrolling Home section row with P3 cards, section header
/// (optional `"See all"` link or caption), loading skeletons, error strip, and
/// Left/Right arrow-key focus navigation via `DirectionalFocusIntent`.
class V2HomeSectionRow extends StatefulWidget {
  /// Section view-model from `HomePresentationController`.
  final HomeSectionState section;

  /// Localized section heading.
  final String title;

  /// Optional localized caption shown at the trailing edge when [onSeeAll] is null.
  final String? caption;

  /// Optional localized `"See all"` link label.
  final String? seeAllLabel;

  /// Optional callback invoked when `"See all"` is activated.
  final VoidCallback? onSeeAll;

  /// Current local timestamp from the injected clock (used for "Added N days ago").
  final DateTime now;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Whether to render the top-start type icon mark on cards (Jump back in).
  final bool showTypeMark;

  /// Called when a card is activated (tap or Enter).
  final ValueChanged<HomeSectionItem>? onItemTap;

  /// Called when a card's hover play button is pressed.
  final ValueChanged<HomeSectionItem>? onItemPlay;

  /// Called when Retry is pressed on an inline section error.
  final VoidCallback? onRetry;

  /// Creates a [V2HomeSectionRow].
  const V2HomeSectionRow({
    super.key,
    required this.section,
    required this.title,
    required this.now,
    this.caption,
    this.seeAllLabel,
    this.onSeeAll,
    this.coversDirectory,
    this.showTypeMark = false,
    this.onItemTap,
    this.onItemPlay,
    this.onRetry,
  });

  @override
  State<V2HomeSectionRow> createState() => _V2HomeSectionRowState();
}

class _V2HomeSectionRowState extends State<V2HomeSectionRow> {
  final ScrollController _scrollController = ScrollController();
  final List<FocusNode> _cardFocusNodes = [];

  @override
  void initState() {
    super.initState();
    _syncFocusNodes();
  }

  @override
  void didUpdateWidget(covariant V2HomeSectionRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.section.items.length != widget.section.items.length) {
      _syncFocusNodes();
    }
  }

  void _syncFocusNodes() {
    final target = widget.section.items.length;
    while (_cardFocusNodes.length < target) {
      _cardFocusNodes.add(
        FocusNode(
          debugLabel:
              'v2_home_${widget.section.id.settingsKey}_card_${_cardFocusNodes.length}',
        ),
      );
    }
    while (_cardFocusNodes.length > target) {
      _cardFocusNodes.removeLast().dispose();
    }
  }

  @override
  void dispose() {
    for (final node in _cardFocusNodes) {
      node.dispose();
    }
    _cardFocusNodes.clear();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleDirectionalFocus(DirectionalFocusIntent intent, bool isRtl) {
    if (_cardFocusNodes.isEmpty) return;
    final currentIdx = _cardFocusNodes.indexWhere((n) => n.hasFocus);
    if (currentIdx < 0) return;

    final int delta;
    switch (intent.direction) {
      case TraversalDirection.right:
        delta = isRtl ? -1 : 1;
      case TraversalDirection.left:
        delta = isRtl ? 1 : -1;
      case TraversalDirection.up:
      case TraversalDirection.down:
        FocusScope.of(context).focusInDirection(intent.direction);
        return;
    }

    final nextIdx = currentIdx + delta;
    if (nextIdx < 0 || nextIdx >= _cardFocusNodes.length) return;
    final nextNode = _cardFocusNodes[nextIdx];
    nextNode.requestFocus();
    final ctx = nextNode.context;
    if (ctx != null) {
      Scrollable.ensureVisible(
        ctx,
        duration: Duration.zero,
        alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final status = widget.section.status;
    if (status == HomeSectionStatus.empty) {
      return const SizedBox.shrink();
    }

    return Column(
      key: Key('v2_home_section_${widget.section.id.settingsKey}'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(context, tokens),
        const SizedBox(height: kV2HomeSectionHeaderToRowGap),
        if (status == HomeSectionStatus.loading)
          _buildLoadingRow()
        else if (status == HomeSectionStatus.error)
          V2ErrorState.inline(
            key: Key('v2_home_section_error_${widget.section.id.settingsKey}'),
            message: context.t(
              widget.section.errorMessageKey ?? 'error.unexpected',
            ),
            onRetry: widget.onRetry,
          )
        else
          _buildLoadedRow(context, tokens),
      ],
    );
  }

  Widget _buildHeader(BuildContext context, V2ThemeTokens tokens) {
    final titleStyle = tokens.typography.headline.copyWith(
      fontSize: kV2HomeSectionTitleSize,
      height: kV2HomeSectionHeaderHeight / kV2HomeSectionTitleSize,
      fontWeight: FontWeight.w700,
      color: tokens.textPrimary,
    );

    return SizedBox(
      height: kV2HomeSectionHeaderHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: BidiText(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: titleStyle,
            ),
          ),
          if (widget.onSeeAll != null &&
              widget.seeAllLabel != null &&
              widget.seeAllLabel!.isNotEmpty) ...[
            const SizedBox(width: V2Space.s3),
            _SeeAllLink(
              key: Key('v2_home_see_all_${widget.section.id.settingsKey}'),
              label: widget.seeAllLabel!,
              onPressed: widget.onSeeAll!,
            ),
          ] else if (widget.caption != null && widget.caption!.isNotEmpty) ...[
            const SizedBox(width: V2Space.s3),
            Flexible(
              child: Text(
                widget.caption!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.end,
                style: tokens.typography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: tokens.textSecondary,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildLoadingRow() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = computeV2HomeCardWidth(constraints.maxWidth);
        const gap = V2Layout.gridColumnsGap;
        final visibleSlots = ((constraints.maxWidth + gap) ~/ (cardWidth + gap))
            .clamp(V2Layout.gridColumnsMin, V2Layout.gridColumnsMax);
        return SingleChildScrollView(
          key: Key('v2_home_skeleton_${widget.section.id.settingsKey}'),
          scrollDirection: Axis.horizontal,
          physics: const NeverScrollableScrollPhysics(),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < visibleSlots; i++) ...[
                if (i > 0) const SizedBox(width: gap),
                SizedBox(
                  width: cardWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      V2SkeletonBlock(
                        width: cardWidth,
                        height: cardWidth,
                        borderRadius: V2Radius.coverGrid,
                      ),
                      const SizedBox(height: 10.0),
                      V2SkeletonBlock(width: cardWidth * 0.78, height: 12.0),
                      const SizedBox(height: 6.0),
                      V2SkeletonBlock(width: cardWidth * 0.54, height: 10.0),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _buildLoadedRow(BuildContext context, V2ThemeTokens tokens) {
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final items = widget.section.items;

    return LayoutBuilder(
      builder: (context, constraints) {
        final cardWidth = computeV2HomeCardWidth(constraints.maxWidth);
        final textScale =
            MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 2.0);
        final rowHeight = cardWidth + 14.0 + (48.0 * textScale);

        return Actions(
          actions: <Type, Action<Intent>>{
            DirectionalFocusIntent: CallbackAction<DirectionalFocusIntent>(
              onInvoke: (intent) {
                _handleDirectionalFocus(intent, isRtl);
                return null;
              },
            ),
          },
          child: FocusTraversalGroup(
            policy: OrderedTraversalPolicy(),
            child: SizedBox(
              height: rowHeight,
              child: ListView.separated(
                key: Key('v2_home_row_list_${widget.section.id.settingsKey}'),
                controller: _scrollController,
                scrollDirection: Axis.horizontal,
                itemCount: items.length,
                separatorBuilder: (_, _) =>
                    const SizedBox(width: V2Layout.gridColumnsGap),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final node = _cardFocusNodes[index];
                  return FocusTraversalOrder(
                    order: NumericFocusOrder(index.toDouble()),
                    child: SizedBox(
                      width: cardWidth,
                      child: _buildCard(context, tokens, item, node, index),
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

  Widget _buildCard(
    BuildContext context,
    V2ThemeTokens tokens,
    HomeSectionItem item,
    FocusNode focusNode,
    int index,
  ) {
    final cardKey =
        Key('v2_home_card_${widget.section.id.settingsKey}_$index');
    final playLabel = '${context.t('common.play')} ${item.title}';

    Widget card;
    switch (item.kind) {
      case HomeCardKind.album:
        card = V2AlbumCard(
          key: cardKey,
          title: item.title,
          subtitle: _albumSubtitle(context, item),
          coverKey: item.coverKey,
          coversDirectory: widget.coversDirectory,
          unavailable: item.unavailable,
          focusNode: focusNode,
          playSemanticLabel: playLabel,
          onTap: () => widget.onItemTap?.call(item),
          onPlayPressed: () => widget.onItemPlay?.call(item),
        );
      case HomeCardKind.track:
        final artist = context.displayArtist(item.subtitle);
        card = V2AlbumCard(
          key: cardKey,
          title: item.title,
          subtitle: artist.isNotEmpty ? artist : item.subtitle,
          coverKey: item.coverKey,
          coversDirectory: widget.coversDirectory,
          unavailable: item.unavailable,
          focusNode: focusNode,
          playSemanticLabel: playLabel,
          onTap: () => widget.onItemTap?.call(item),
          onPlayPressed: () => widget.onItemPlay?.call(item),
        );
      case HomeCardKind.playlist:
        final count = item.trackCount ?? 0;
        card = V2PlaylistCard(
          key: cardKey,
          title: item.title,
          subtitle: context.t(
            'home.playlistTypeSubtitle',
            args: {'count': context.formatCountLocalized(count)},
          ),
          covers: _playlistCovers(item),
          coversDirectory: widget.coversDirectory,
          focusNode: focusNode,
          playSemanticLabel: playLabel,
          onTap: () => widget.onItemTap?.call(item),
          onPlayPressed: () => widget.onItemPlay?.call(item),
        );
      case HomeCardKind.smartPlaylist:
        final sp = item.smartPlaylist;
        final builtinKey = SmartPlaylistBuiltIns.titleKeyFor(sp?.builtinKey);
        final title = builtinKey != null ? context.t(builtinKey) : item.title;
        final count = item.trackCount ?? sp?.trackCount ?? 0;
        card = V2PlaylistCard(
          key: cardKey,
          title: title,
          subtitle: context.t(
            'home.smartTrackCount',
            args: {'count': context.formatCountLocalized(count)},
          ),
          covers: _playlistCovers(item),
          isSmart: true,
          smartBadgeLabel: context.t('home.smartBadge'),
          coversDirectory: widget.coversDirectory,
          focusNode: focusNode,
          playSemanticLabel: playLabel,
          onTap: () => widget.onItemTap?.call(item),
          onPlayPressed: () => widget.onItemPlay?.call(item),
        );
      case HomeCardKind.artist:
        card = V2ArtistCard(
          key: cardKey,
          name: context.displayArtist(item.title),
          subtitle: item.subtitle,
          coverKey: item.coverKey,
          coversDirectory: widget.coversDirectory,
          focusNode: focusNode,
          playSemanticLabel: playLabel,
          onTap: () => widget.onItemTap?.call(item),
          onPlayPressed: () => widget.onItemPlay?.call(item),
        );
    }

    if (!widget.showTypeMark || item.kind == HomeCardKind.smartPlaylist) {
      return card;
    }

    final IconData markIcon = switch (item.kind) {
      HomeCardKind.album => Icons.album_outlined,
      HomeCardKind.playlist => Icons.queue_music_rounded,
      HomeCardKind.artist => Icons.person_outline_rounded,
      HomeCardKind.track => Icons.music_note_rounded,
      HomeCardKind.smartPlaylist => Icons.auto_awesome_rounded,
    };

    return Stack(
      clipBehavior: Clip.none,
      children: [
        card,
        PositionedDirectional(
          start: V2Space.s2,
          top: V2Space.s2,
          child: IgnorePointer(
            child: Container(
              width: kV2HomeTypeMarkSize,
              height: kV2HomeTypeMarkSize,
              decoration: BoxDecoration(
                color: tokens.badgeCoverScrim,
                borderRadius: BorderRadius.circular(kV2HomeTypeMarkRadius),
                border: Border.all(color: tokens.borderDefault, width: 1.0),
              ),
              child: Center(
                child: Icon(
                  markIcon,
                  size: kV2HomeTypeMarkIconSize,
                  color: tokens.badgeNeutralText,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _albumSubtitle(BuildContext context, HomeSectionItem item) {
    if (widget.section.id == HomeSectionId.recentlyAdded &&
        item.addedAt != null) {
      return _formatAddedRelative(context, item.addedAt!);
    }
    final artist = context.displayArtist(item.subtitle);
    if (widget.showTypeMark && artist.isNotEmpty) {
      return context.t('home.albumTypeSubtitle', args: {'artist': artist});
    }
    return artist;
  }

  String _formatAddedRelative(BuildContext context, DateTime addedAt) {
    final nowLocal = widget.now.isUtc ? widget.now.toLocal() : widget.now;
    final addedLocal = addedAt.isUtc ? addedAt.toLocal() : addedAt;
    final diffDays = nowLocal.difference(addedLocal).inDays;
    if (diffDays <= 0) {
      return context.t('home.addedToday');
    }
    if (diffDays < 7) {
      return context.t(
        'home.addedDaysAgo',
        args: {'days': context.formatCountLocalized(diffDays)},
      );
    }
    final weeks = diffDays ~/ 7;
    return context.t(
      'home.addedWeeksAgo',
      args: {'weeks': context.formatCountLocalized(weeks)},
    );
  }

  List<V2PlaylistCoverRef> _playlistCovers(HomeSectionItem item) {
    if (item.mosaicCoverKeys.isNotEmpty) {
      return [
        for (final key in item.mosaicCoverKeys)
          V2PlaylistCoverRef(name: item.title, coverKey: key),
      ];
    }
    if (item.coverKey != null && item.coverKey!.isNotEmpty) {
      return [V2PlaylistCoverRef(name: item.title, coverKey: item.coverKey)];
    }
    return const [];
  }
}

class _SeeAllLink extends StatefulWidget {
  final String label;
  final VoidCallback onPressed;

  const _SeeAllLink({
    super.key,
    required this.label,
    required this.onPressed,
  });

  @override
  State<_SeeAllLink> createState() => _SeeAllLinkState();
}

class _SeeAllLinkState extends State<_SeeAllLink> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final color = (_hovered || _focused)
        ? tokens.textPrimary
        : tokens.textSecondary;

    // Spec stage6-02: "See all" uses hand cursor.
    return Semantics(
      button: true,
      label: widget.label,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.click,
          onFocusChange: (v) => setState(() => _focused = v),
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
            onTap: widget.onPressed,
            child: Container(
              padding: const EdgeInsetsDirectional.symmetric(
                horizontal: V2Space.s1,
                vertical: 2.0,
              ),
              decoration: _focused
                  ? BoxDecoration(
                      borderRadius: BorderRadius.circular(V2Radius.xs),
                      border: Border.all(
                        color: tokens.stateFocusRing,
                        width: 1.5,
                      ),
                    )
                  : null,
              child: Text(
                widget.label,
                maxLines: 1,
                softWrap: false,
                style: tokens.typography.body.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

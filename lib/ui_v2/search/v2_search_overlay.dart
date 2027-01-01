import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide ShortcutRegistry;
import 'package:flutter/services.dart' show KeyDownEvent, KeyRepeatEvent;
import 'package:path/path.dart' as p;

import '../../features/search/quick_search_controller.dart';
import '../../features/search/quick_search_models.dart';
import '../../features/shell/shell_controller.dart';
import '../../library/models.dart';
import '../../ui/artist_names/artist_name_scope.dart';
import '../../ui/glass/glass_scope.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../../ui/settings/app_shortcuts.dart';
import '../../ui/settings/shortcut_registry.dart';
import '../components/v2_artwork.dart';
import '../components/v2_button.dart';
import '../components/v2_surface.dart';
import '../patterns/v2_empty_error.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// UI v2 Quick Search overlay (`Search.dc.html`, `stage6-06-fullscreen-search-states-spec.md` §3).
///
/// * Opens/closes via [shellController.searchOpen].
/// * Full-window scrim (`V2SystemUi.searchScrim`), centered glass panel
///   (`width: V2SystemUi.searchWidth` = `680 px`, `radius: 22`, `glassFillAlpha: 0.78`,
///   at most one `BackdropFilter`).
/// * Autofocused input with IME composition guard (Arabic / CJK composition
///   never triggers premature search or Enter activation).
/// * Traps focus while open and restores focus to the previous focus owner
///   when closed.
/// * Uses `app_shortcuts.dart` helpers only (zero direct key-code literals).
class V2SearchOverlay extends StatefulWidget {
  /// Shell controller owning `searchOpen` visibility.
  final ShellController shellController;

  /// Pure search state & command controller.
  final QuickSearchController controller;

  /// Optional shortcut registry for custom `search.quick` toggle key.
  final ShortcutRegistry? shortcutRegistry;

  /// Creates a [V2SearchOverlay].
  const V2SearchOverlay({
    super.key,
    required this.shellController,
    required this.controller,
    this.shortcutRegistry,
  });

  static const double _panelRadius = V2Layout.sidebarCollapsedPanelRadius;
  static const double _panelGlassAlpha = 0.78;
  static const double _fieldRowHeight = 60.0;
  static const double _footerHeight = 44.0;
  static const double _resultRowHeight = 48.0;
  static const double _coverSize = 36.0;
  static const double _topOffset = 96.0;
  static const double _maxPanelHeight = 540.0;

  @override
  State<V2SearchOverlay> createState() => _V2SearchOverlayState();
}

class _V2SearchOverlayState extends State<V2SearchOverlay> {
  final TextEditingController _textController = TextEditingController();
  final FocusNode _inputFocusNode = FocusNode();
  final FocusScopeNode _trapScopeNode = FocusScopeNode();

  FocusNode? _previousFocusNode;
  bool _wasOpen = false;

  @override
  void initState() {
    super.initState();
    _wasOpen = widget.shellController.isSearchOpen;
    widget.shellController.addListener(_onShellChanged);
    _textController.addListener(_onTextChanged);

    if (_wasOpen) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.shellController.isSearchOpen) {
          _inputFocusNode.requestFocus();
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant V2SearchOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.shellController != widget.shellController) {
      oldWidget.shellController.removeListener(_onShellChanged);
      widget.shellController.addListener(_onShellChanged);
      _wasOpen = widget.shellController.isSearchOpen;
    }
  }

  @override
  void dispose() {
    widget.shellController.removeListener(_onShellChanged);
    _textController.removeListener(_onTextChanged);
    _textController.dispose();
    _inputFocusNode.dispose();
    _trapScopeNode.dispose();
    super.dispose();
  }

  bool get _isImeComposing {
    final composing = _textController.value.composing;
    return composing.isValid && !composing.isCollapsed;
  }

  void _onShellChanged() {
    final isOpen = widget.shellController.isSearchOpen;
    if (isOpen == _wasOpen) return;
    _wasOpen = isOpen;

    if (isOpen) {
      final currentFocus = FocusManager.instance.primaryFocus;
      if (currentFocus != null &&
          currentFocus != _inputFocusNode &&
          currentFocus != _trapScopeNode) {
        _previousFocusNode = currentFocus;
      }
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.shellController.isSearchOpen) {
          _inputFocusNode.requestFocus();
        }
      });
    } else {
      final prev = _previousFocusNode;
      _previousFocusNode = null;
      if (prev != null && prev.canRequestFocus) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && !widget.shellController.isSearchOpen && prev.canRequestFocus) {
            prev.requestFocus();
          }
        });
      }
    }
  }

  void _onTextChanged() {
    if (_isImeComposing) return;
    final text = _textController.text;
    if (text != widget.controller.query) {
      widget.controller.setQuery(text);
    }
  }

  void _closeOverlay() {
    widget.shellController.closeSearch();
  }

  void _clearQuery() {
    _textController.clear();
    widget.controller.clear();
    _inputFocusNode.requestFocus();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.ignored;
    }

    // Do not intercept keys while IME composition (e.g. Arabic/CJK) is active.
    if (_isImeComposing) {
      return KeyEventResult.ignored;
    }

    final registry = widget.shortcutRegistry;
    final quickBinding = registry?.bindingFor('search.quick');
    final isToggleShortcut = event is KeyDownEvent &&
        quickBinding != null &&
        !quickBinding.isSingleKeyOrShiftOnly &&
        registry!.matches(event, 'search.quick');

    if (matchesShortcut(event, AppShortcutId.back) || isToggleShortcut) {
      _closeOverlay();
      return KeyEventResult.handled;
    }

    if (widget.controller.flatItems.isEmpty) {
      return KeyEventResult.ignored;
    }

    if (isArrowDownKey(event)) {
      widget.controller.moveSelectionDown();
      return KeyEventResult.handled;
    }
    if (isArrowUpKey(event)) {
      widget.controller.moveSelectionUp();
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent && isEnterKey(event)) {
      unawaited(widget.controller.activateSelected());
      return KeyEventResult.handled;
    }

    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = GlassScope.maybeOf(context)?.reduceMotion ?? false;
    final animDuration =
        reduceMotion ? Duration.zero : const Duration(milliseconds: 160);

    return ListenableBuilder(
      listenable: widget.shellController,
      builder: (context, _) {
        final isOpen = widget.shellController.isSearchOpen;

        return AnimatedSwitcher(
          duration: animDuration,
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          child: !isOpen
              ? const SizedBox.shrink(key: Key('v2_search_overlay_closed'))
              : _buildOpenOverlay(context),
        );
      },
    );
  }

  Widget _buildOpenOverlay(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return FocusScope(
      key: const Key('v2_search_overlay_open'),
      node: _trapScopeNode,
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

          final panelWidth = math.min(
            V2SystemUi.searchWidth,
            math.max(280.0, maxW - V2Space.s6 * 2),
          );
          final topOffset = maxH < 680.0
              ? math.max(V2Space.s4, maxH * 0.08)
              : V2SearchOverlay._topOffset;
          final maxPanelH = math.min(
            V2SearchOverlay._maxPanelHeight,
            math.max(240.0, maxH - topOffset - V2Space.s6),
          );

          return Stack(
            children: [
              // Dim scrim
              Positioned.fill(
                child: GestureDetector(
                  key: const Key('v2_search_scrim'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _closeOverlay,
                  child: const ColoredBox(color: V2SystemUi.searchScrim),
                ),
              ),

              // Centered glass search dialog
              Align(
                alignment: AlignmentDirectional.topCenter,
                child: Padding(
                  padding: EdgeInsetsDirectional.only(
                    top: topOffset,
                    start: V2Space.s6,
                    end: V2Space.s6,
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: panelWidth,
                      maxHeight: maxPanelH,
                    ),
                    child: Semantics(
                      scopesRoute: true,
                      explicitChildNodes: true,
                      label: context.t('quickSearch.placeholder'),
                      child: V2Surface(
                        key: const Key('v2_search_panel_surface'),
                        kind: V2SurfaceKind.glass,
                        elevation: V2SurfaceElevation.e4,
                        borderRadius: V2SearchOverlay._panelRadius,
                        glassFillAlpha: V2SearchOverlay._panelGlassAlpha,
                        child: ListenableBuilder(
                          listenable: widget.controller,
                          builder: (context, _) {
                            return Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                _buildFieldRow(context, tokens),
                                Flexible(
                                  child: _buildBody(context, tokens),
                                ),
                                _buildFooter(context, tokens),
                              ],
                            );
                          },
                        ),
                      ),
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

  Widget _buildFieldRow(BuildContext context, V2ThemeTokens tokens) {
    final query = widget.controller.query;
    final queryDirection = query.isEmpty ? null : textDirectionFor(query);
    final total = widget.controller.totalCount;

    return Container(
      height: V2SearchOverlay._fieldRowHeight,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 18.0),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: tokens.borderSubtle, width: 1.0),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.search_rounded,
            size: 20.0,
            color: tokens.textSecondary,
          ),
          const SizedBox(width: V2Space.s3),
          Expanded(
            child: TextField(
              key: const Key('v2_search_input'),
              controller: _textController,
              focusNode: _inputFocusNode,
              autofocus: true,
              textDirection: queryDirection,
              cursorColor: tokens.accent,
              cursorWidth: 1.5,
              style: tokens.typography.titleS.copyWith(
                fontSize: 17.0,
                fontWeight: FontWeight.w600,
                color: tokens.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: context.t('quickSearch.placeholder'),
                hintStyle: tokens.typography.titleS.copyWith(
                  fontSize: 17.0,
                  fontWeight: FontWeight.w500,
                  color: tokens.textSecondary,
                ),
                border: InputBorder.none,
                isDense: true,
                contentPadding: EdgeInsets.zero,
              ),
            ),
          ),
          if (widget.controller.status == QuickSearchStatus.results &&
              total > 0) ...[
            const SizedBox(width: V2Space.s2),
            Text(
              context.t(
                'search.resultsCount',
                args: {'count': context.formatCountLocalized(total)},
              ),
              maxLines: 1,
              softWrap: false,
              style: tokens.typography.bodyS.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ],
          if (_textController.text.isNotEmpty) ...[
            const SizedBox(width: V2Space.s2),
            V2Button.icon(
              key: const Key('v2_search_clear_button'),
              icon: Icons.close_rounded,
              semanticLabel: context.t('common.clear'),
              tooltip: context.t('common.clear'),
              variant: V2ButtonVariant.ghost,
              size: V2ButtonSize.sm,
              onPressed: _clearQuery,
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context, V2ThemeTokens tokens) {
    switch (widget.controller.status) {
      case QuickSearchStatus.idle:
        return Padding(
          key: const Key('v2_search_idle'),
          padding: const EdgeInsetsDirectional.symmetric(
            horizontal: V2Space.s6,
            vertical: 32.0,
          ),
          child: Center(
            child: Text(
              context.t('quickSearch.hint'),
              textAlign: TextAlign.center,
              style: tokens.typography.body.copyWith(
                color: tokens.textSecondary,
              ),
            ),
          ),
        );

      case QuickSearchStatus.loading:
        return const _V2SearchSkeleton(key: Key('v2_search_loading'));

      case QuickSearchStatus.empty:
        return Padding(
          key: const Key('v2_search_empty'),
          padding: const EdgeInsetsDirectional.symmetric(vertical: V2Space.s6),
          child: Center(
            child: V2EmptyState.compact(
              icon: Icons.search_off_rounded,
              title: context.t('quickSearch.noResults'),
              description: context.t('quickSearch.hint'),
            ),
          ),
        );

      case QuickSearchStatus.error:
        return Padding(
          key: const Key('v2_search_error'),
          padding: const EdgeInsetsDirectional.symmetric(vertical: V2Space.s6),
          child: Center(
            child: V2ErrorState.compact(
              title: context.t('search.errorTitle'),
              message: context.t('quickSearch.noResults'),
              retryLabel: context.t('common.retry'),
              onRetry: () => unawaited(widget.controller.retry()),
            ),
          ),
        );

      case QuickSearchStatus.results:
        return _buildResultsList(context, tokens);
    }
  }

  Widget _buildResultsList(BuildContext context, V2ThemeTokens tokens) {
    final artists = widget.controller.artists;
    final albums = widget.controller.albums;
    final tracks = widget.controller.tracks;
    final query = widget.controller.trimmedQuery;
    var flatIndex = 0;

    return SingleChildScrollView(
      key: const Key('v2_search_results'),
      padding: const EdgeInsetsDirectional.fromSTEB(
        V2Space.s2,
        V2Space.s2,
        V2Space.s2,
        V2Space.s1,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (artists.isNotEmpty) ...[
            _buildGroupHeader(
              context.t('quickSearch.sectionArtists').toUpperCase(),
              tokens,
              isFirst: true,
            ),
            for (final artist in artists)
              _buildArtistRow(context, tokens, artist, query, flatIndex++),
          ],
          if (albums.isNotEmpty) ...[
            _buildGroupHeader(
              context.t('quickSearch.sectionAlbums').toUpperCase(),
              tokens,
              isFirst: artists.isEmpty,
            ),
            for (final album in albums)
              _buildAlbumRow(context, tokens, album, query, flatIndex++),
          ],
          if (tracks.isNotEmpty) ...[
            _buildGroupHeader(
              context.t('quickSearch.sectionTracks').toUpperCase(),
              tokens,
              isFirst: artists.isEmpty && albums.isEmpty,
            ),
            for (final track in tracks)
              _buildTrackRow(context, tokens, track, query, flatIndex++),
          ],
        ],
      ),
    );
  }

  Widget _buildGroupHeader(
    String label,
    V2ThemeTokens tokens, {
    required bool isFirst,
  }) {
    return Padding(
      padding: EdgeInsetsDirectional.fromSTEB(
        10.0,
        isFirst ? V2Space.s2 : V2Space.s3,
        10.0,
        V2Space.s1,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: tokens.typography.overline.copyWith(
          color: tokens.textTertiary,
        ),
      ),
    );
  }

  Widget _buildArtistRow(
    BuildContext context,
    V2ThemeTokens tokens,
    ArtistSummary artist,
    String query,
    int flatIndex,
  ) {
    final displayName = context.displayArtist(artist.name);
    final subtitle = context.t(
      'artists.albumsAndTracks',
      args: {
        'albums': context.formatCountLocalized(artist.albumCount),
        'tracks': context.formatCountLocalized(artist.trackCount),
      },
    );
    return _V2SearchResultRow(
      key: ValueKey('v2_search_artist_${artist.name}'),
      title: displayName,
      subtitle: subtitle,
      query: query,
      coverKey: null,
      isSelected: widget.controller.selectedIndex == flatIndex,
      onHover: () => widget.controller.setSelectedIndex(flatIndex),
      onTap: () => unawaited(
        widget.controller.activate(QuickSearchArtistItem(artist)),
      ),
    );
  }

  Widget _buildAlbumRow(
    BuildContext context,
    V2ThemeTokens tokens,
    AlbumSummary album,
    String query,
    int flatIndex,
  ) {
    final artistName = context.displayArtist(
      album.displayArtist ?? album.albumArtist,
    );
    final countStr = context.formatCountLocalized(album.trackCount);
    final subtitle =
        artistName.isNotEmpty ? '$artistName · $countStr' : countStr;

    return _V2SearchResultRow(
      key: ValueKey('v2_search_album_${album.album}'),
      title: album.album,
      subtitle: subtitle,
      query: query,
      coverKey: album.coverKey,
      isSelected: widget.controller.selectedIndex == flatIndex,
      onHover: () => widget.controller.setSelectedIndex(flatIndex),
      onTap: () => unawaited(
        widget.controller.activate(QuickSearchAlbumItem(album)),
      ),
    );
  }

  Widget _buildTrackRow(
    BuildContext context,
    V2ThemeTokens tokens,
    Track track,
    String query,
    int flatIndex,
  ) {
    final title = track.title ?? p.basename(track.path);
    final artist = context.displayArtist(track.artist ?? '');
    final album = track.album ?? '';
    final subtitle = (artist.isNotEmpty && album.isNotEmpty)
        ? '$artist · $album'
        : (artist.isNotEmpty ? artist : album);
    final duration = context.formatDurationLocalized(
      Duration(milliseconds: track.durationMs),
    );

    return _V2SearchResultRow(
      key: ValueKey('v2_search_track_${track.path}'),
      title: title,
      subtitle: subtitle,
      query: query,
      coverKey: track.coverKey,
      trailingText: duration,
      isSelected: widget.controller.selectedIndex == flatIndex,
      onHover: () => widget.controller.setSelectedIndex(flatIndex),
      onTap: () => unawaited(
        widget.controller.activate(QuickSearchTrackItem(track)),
      ),
    );
  }

  Widget _buildFooter(BuildContext context, V2ThemeTokens tokens) {
    return Container(
      height: V2SearchOverlay._footerHeight,
      padding: const EdgeInsetsDirectional.symmetric(horizontal: 18.0),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: tokens.borderSubtle, width: 1.0),
        ),
      ),
      child: Row(
        children: [
          const _V2KeyCap(label: '↑'),
          const SizedBox(width: V2Space.s1),
          const _V2KeyCap(label: '↓'),
          const SizedBox(width: 6.0),
          Text(
            context.t('search.navigate'),
            maxLines: 1,
            softWrap: false,
            style: tokens.typography.bodyS.copyWith(
              color: tokens.textSecondary,
            ),
          ),
          const Spacer(),
          _V2KeyCap(label: context.t('search.keyEsc')),
          const SizedBox(width: 6.0),
          Text(
            context.t('common.close'),
            maxLines: 1,
            softWrap: false,
            style: tokens.typography.bodyS.copyWith(
              color: tokens.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

class _V2SearchResultRow extends StatelessWidget {
  final String title;
  final String subtitle;
  final String query;
  final String? coverKey;
  final String? trailingText;
  final bool isSelected;
  final VoidCallback onHover;
  final VoidCallback onTap;

  const _V2SearchResultRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.query,
    this.coverKey,
    this.trailingText,
    required this.isSelected,
    required this.onHover,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final spans = splitQuickSearchHighlight(title, query);

    return Semantics(
      button: true,
      selected: isSelected,
      label: title,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => onHover(),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            height: V2SearchOverlay._resultRowHeight,
            padding: const EdgeInsetsDirectional.symmetric(horizontal: 10.0),
            decoration: BoxDecoration(
              color: isSelected ? tokens.stateSelected : null,
              borderRadius: BorderRadius.circular(V2Radius.controlLarge),
              border: isSelected
                  ? Border.all(color: tokens.borderSubtle, width: 1.0)
                  : null,
            ),
            child: Row(
              children: [
                V2Artwork(
                  coverKey: coverKey,
                  name: title,
                  size: V2SearchOverlay._coverSize,
                  radiusPreset: V2ArtworkRadius.row,
                ),
                const SizedBox(width: 14.0),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            for (final s in spans)
                              TextSpan(
                                text: s.text,
                                style: tokens.typography.bodyL.copyWith(
                                  fontWeight: s.isMatch
                                      ? FontWeight.w800
                                      : FontWeight.w600,
                                  color: s.isMatch
                                      ? tokens.accentText
                                      : tokens.textPrimary,
                                ),
                              ),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subtitle.isNotEmpty)
                        BidiText(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: tokens.typography.bodyS.copyWith(
                            color: tokens.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
                if (trailingText != null) ...[
                  const SizedBox(width: V2Space.s2),
                  Text(
                    trailingText!,
                    maxLines: 1,
                    softWrap: false,
                    style: tokens.typography.bodyS.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
                ],
                if (isSelected) ...[
                  const SizedBox(width: V2Space.s2),
                  _V2KeyCap(label: context.t('search.keyEnter')),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _V2KeyCap extends StatelessWidget {
  final String label;

  const _V2KeyCap({required this.label});

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 18.0),
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: 6.0,
        vertical: 1.0,
      ),
      decoration: BoxDecoration(
        color: tokens.stateSelected,
        borderRadius: BorderRadius.circular(5.0),
        border: Border.all(color: tokens.borderDefault, width: 1.0),
      ),
      child: Text(
        label,
        textAlign: TextAlign.center,
        maxLines: 1,
        softWrap: false,
        style: tokens.typography.caption.copyWith(
          fontSize: 11.0,
          fontWeight: FontWeight.w700,
          color: tokens.textPrimary,
        ),
      ),
    );
  }
}

class _V2SearchSkeleton extends StatelessWidget {
  const _V2SearchSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.all(V2Space.s3),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 4; i++) ...[
            if (i > 0) const SizedBox(height: V2Space.s2),
            Container(
              height: V2SearchOverlay._resultRowHeight,
              decoration: BoxDecoration(
                color: tokens.surface2,
                borderRadius: BorderRadius.circular(V2Radius.controlLarge),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

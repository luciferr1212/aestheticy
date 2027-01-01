import 'package:flutter/material.dart';

import '../../../features/home/home_presentation_state.dart';
import '../../../ui/artist_names/artist_name_scope.dart';
import '../../../ui/l10n/app_strings.dart';
import '../../../ui/l10n/number_format.dart';
import '../../components/v2_artwork.dart';
import '../../components/v2_button.dart';
import '../../components/v2_surface.dart';
import '../../theme/v2_theme_extension.dart';
import '../../tokens/generated/v2_tokens.g.dart';

/// Minimum height of the Home Continue listening hero card (`Home.dc.html`: `height: 200px`).
const double kV2HomeHeroMinHeight = 200.0;

/// Primary square cover size inside the hero card (`Home.dc.html`: `152px`).
const double kV2HomeHeroCoverSize = 152.0;

/// Compact cover size when content width is narrow (`< 620 px`).
const double kV2HomeHeroCompactCoverSize = 112.0;

/// Column gap inside the hero card (`Home.dc.html`: `column-gap: 28px`).
const double kV2HomeHeroColumnGap = 28.0;

/// Fixed width of the UP NEXT well inside the hero card (`Home.dc.html`: `296px`).
const double kV2HomeUpNextWidth = 296.0;

/// Maximum width of the hero progress track + elapsed time row (`Home.dc.html`: `max-width: 420px`).
const double kV2HomeHeroProgressMaxWidth = 420.0;

/// Horizontal padding inside the UP NEXT well (`Home.dc.html`: `padding: 10px 14px`).
const double kV2HomeUpNextPaddingH = 14.0;

/// Vertical padding inside the UP NEXT well (`Home.dc.html`: `padding: 10px 14px`).
const double kV2HomeUpNextPaddingV = 10.0;

/// Single UP NEXT row height (`Home.dc.html`: `height: 44px`).
const double kV2HomeUpNextRowHeight = 44.0;

/// Cover size inside each UP NEXT row (`Home.dc.html`: `40px`).
const double kV2HomeUpNextCoverSize = 40.0;

/// Breakpoint width below which the UP NEXT well stacks below the hero body.
const double kV2HomeHeroUpNextStackBreakpoint = 760.0;

/// Breakpoint width below which the hero cover steps down to compact size.
const double kV2HomeHeroCompactBreakpoint = 560.0;

/// Matte `surface1` + `e2` Continue listening / Now Playing hero card matching
/// `Home.dc.html` and `stage6-02-shell-and-home-spec.md` §D.2.
class V2HomeHeroCard extends StatelessWidget {
  /// Immutable hero state from `HomePresentationController`.
  final HomeContinueState state;

  /// Optional covers directory override for tests.
  final String? coversDirectory;

  /// Called when tapping Resume on a saved session.
  final VoidCallback? onResume;

  /// Called when tapping Play/Pause while a track is actively loaded.
  final VoidCallback? onTogglePlayPause;

  /// Called when tapping the active Now Playing cover/title.
  final VoidCallback? onOpenNowPlaying;

  /// Called when tapping Shuffle library.
  final VoidCallback? onShuffleLibrary;

  /// Called when tapping Browse albums in idle/stale states.
  final VoidCallback? onBrowseAlbums;

  /// Called when tapping an interactive item in the UP NEXT well.
  final ValueChanged<HomeUpNextItem>? onUpNextTap;

  /// Creates a [V2HomeHeroCard].
  const V2HomeHeroCard({
    super.key,
    required this.state,
    this.coversDirectory,
    this.onResume,
    this.onTogglePlayPause,
    this.onOpenNowPlaying,
    this.onShuffleLibrary,
    this.onBrowseAlbums,
    this.onUpNextTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isCompact = width < kV2HomeHeroCompactBreakpoint;
        final showUpNextInline =
            state.upNext.isNotEmpty && width >= kV2HomeHeroUpNextStackBreakpoint;
        final showUpNextStacked =
            state.upNext.isNotEmpty && !showUpNextInline;
        final coverSize = isCompact
            ? kV2HomeHeroCompactCoverSize
            : kV2HomeHeroCoverSize;

        final Widget mainRow = Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildCover(context, tokens, coverSize),
            SizedBox(
              width: isCompact ? V2Space.s4 : kV2HomeHeroColumnGap,
            ),
            Expanded(child: _buildCenterColumn(context, tokens)),
            if (showUpNextInline) ...[
              const SizedBox(width: kV2HomeHeroColumnGap),
              SizedBox(
                width: kV2HomeUpNextWidth,
                child: _buildUpNextWell(context, tokens),
              ),
            ],
          ],
        );

        return V2Surface(
          key: Key('v2_home_hero_${state.mode.name}'),
          kind: V2SurfaceKind.matte,
          elevation: V2SurfaceElevation.e2,
          backgroundColor: tokens.surface1,
          borderRadius: V2Radius.lg,
          padding: EdgeInsetsDirectional.all(isCompact ? V2Space.s4 : V2Space.s6),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kV2HomeHeroMinHeight - (V2Space.s6 * 2),
            ),
            child: showUpNextStacked
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      mainRow,
                      const SizedBox(height: V2Space.s4),
                      _buildUpNextWell(context, tokens),
                    ],
                  )
                : mainRow,
          ),
        );
      },
    );
  }

  Widget _buildCover(
    BuildContext context,
    V2ThemeTokens tokens,
    double size,
  ) {
    if (state.mode == HomeHeroMode.idle ||
        state.mode == HomeHeroMode.staleSession) {
      return V2Surface(
        kind: V2SurfaceKind.well,
        width: size,
        height: size,
        borderRadius: V2Radius.coverGrid,
        child: Center(
          child: Icon(
            state.isStaleSession
                ? Icons.cloud_off_rounded
                : Icons.graphic_eq_rounded,
            size: size * 0.34,
            color: state.isStaleSession ? tokens.textTertiary : tokens.accent,
          ),
        ),
      );
    }

    Widget art = V2Artwork(
      name: state.title,
      size: size,
      coverKey: state.coverKey,
      coversDirectory: coversDirectory,
      radiusPreset: V2ArtworkRadius.grid,
      showShadow: true,
    );

    if (state.isNowPlaying && onOpenNowPlaying != null) {
      art = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpenNowPlaying,
        child: art,
      );
    }
    return art;
  }

  Widget _buildCenterColumn(BuildContext context, V2ThemeTokens tokens) {
    final overlineRaw = switch (state.mode) {
      HomeHeroMode.nowPlaying => context.t('home.nowPlaying'),
      HomeHeroMode.resume => context.t('home.continueListening'),
      HomeHeroMode.staleSession => context.t('home.resumeLastSession'),
      HomeHeroMode.idle => context.t('home.continueListening'),
    };
    final overline = tokens.typography.uppercaseOverline
        ? overlineRaw.toUpperCase()
        : overlineRaw;

    final title = switch (state.mode) {
      HomeHeroMode.nowPlaying || HomeHeroMode.resume => state.title,
      HomeHeroMode.staleSession => context.t('home.staleSessionTitle'),
      HomeHeroMode.idle => context.t('home.readyTitle'),
    };

    final subtitle = _buildSubtitle(context);
    final showProgress =
        (state.isNowPlaying || state.canResume) && state.durationMs > 0;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          overline,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: tokens.typography.overline.copyWith(
            color: tokens.textTertiary,
          ),
        ),
        const SizedBox(height: V2Space.s1),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: state.isNowPlaying ? onOpenNowPlaying : null,
          child: BidiText(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.typography.displayS.copyWith(
              color: tokens.textPrimary,
            ),
          ),
        ),
        if (subtitle.isNotEmpty) ...[
          const SizedBox(height: 2.0),
          BidiText(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tokens.typography.bodyL.copyWith(
              color: tokens.textSecondary,
            ),
          ),
        ],
        if (showProgress) ...[
          const SizedBox(height: V2Space.s3),
          _buildProgressRow(context, tokens),
        ],
        const SizedBox(height: V2Space.s4),
        _buildActions(context),
      ],
    );
  }

  String _buildSubtitle(BuildContext context) {
    switch (state.mode) {
      case HomeHeroMode.idle:
        return context.t('home.readySubtitle');
      case HomeHeroMode.staleSession:
        return context.t('home.staleSessionSubtitle');
      case HomeHeroMode.nowPlaying:
      case HomeHeroMode.resume:
        final artist = context.displayArtist(state.artist);
        final album = state.album?.trim() ?? '';
        if (artist.isNotEmpty && album.isNotEmpty) {
          return '$artist · $album';
        }
        if (artist.isNotEmpty) return artist;
        if (album.isNotEmpty) return album;
        if (state.canResume && state.savedTrackCount > 0) {
          return context.t(
            'home.resumeTracksCount',
            args: {
              'count': context.formatCountLocalized(state.savedTrackCount),
            },
          );
        }
        return '';
    }
  }

  Widget _buildProgressRow(BuildContext context, V2ThemeTokens tokens) {
    final elapsedText = context.formatDurationLocalized(
      Duration(milliseconds: state.positionMs),
    );
    final totalText = context.formatDurationLocalized(
      Duration(milliseconds: state.durationMs),
    );

    // Spec stage6-02: time and progress stay LTR even in Arabic RTL.
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: kV2HomeHeroProgressMaxWidth),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: V2ComponentTokens.progressHeight,
                clipBehavior: Clip.antiAlias,
                decoration: BoxDecoration(
                  color: tokens.progressTrack,
                  borderRadius: BorderRadius.circular(
                    V2ComponentTokens.progressRadius,
                  ),
                ),
                child: FractionallySizedBox(
                  alignment: AlignmentDirectional.centerStart,
                  widthFactor: state.progress,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: tokens.accent,
                      borderRadius: BorderRadius.circular(
                        V2ComponentTokens.progressRadius,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: V2Space.s3),
            Text(
              '$elapsedText / $totalText',
              maxLines: 1,
              softWrap: false,
              style: tokens.typography.bodyS.copyWith(
                color: tokens.textSecondary,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    final Widget primaryButton = switch (state.mode) {
      HomeHeroMode.nowPlaying => V2Button(
          key: const Key('v2_home_hero_play_pause'),
          label: state.isPlaying
              ? context.t('common.pause')
              : context.t('common.play'),
          icon: state.isPlaying
              ? Icons.pause_rounded
              : Icons.play_arrow_rounded,
          variant: V2ButtonVariant.primary,
          size: V2ButtonSize.lg,
          onPressed: onTogglePlayPause,
        ),
      HomeHeroMode.resume => V2Button(
          key: const Key('v2_home_hero_resume_button'),
          label: context.t('home.resumeAction'),
          icon: Icons.play_arrow_rounded,
          variant: V2ButtonVariant.primary,
          size: V2ButtonSize.lg,
          onPressed: onResume,
        ),
      HomeHeroMode.staleSession || HomeHeroMode.idle => V2Button(
          key: const Key('v2_home_hero_browse_button'),
          label: context.t('home.browseAlbums'),
          variant: V2ButtonVariant.primary,
          size: V2ButtonSize.lg,
          onPressed: onBrowseAlbums,
        ),
    };

    return Wrap(
      spacing: V2Space.s3,
      runSpacing: V2Space.s2,
      children: [
        primaryButton,
        if (state.hasLibraryTracks && onShuffleLibrary != null)
          V2Button(
            key: const Key('v2_home_hero_shuffle_button'),
            label: context.t('home.shuffleLibrary'),
            variant: V2ButtonVariant.secondary,
            size: V2ButtonSize.lg,
            onPressed: onShuffleLibrary,
          ),
      ],
    );
  }

  Widget _buildUpNextWell(BuildContext context, V2ThemeTokens tokens) {
    final overlineRaw = context.t('home.upNext');
    final overline = tokens.typography.uppercaseOverline
        ? overlineRaw.toUpperCase()
        : overlineRaw;

    return V2Surface(
      key: const Key('v2_home_hero_up_next'),
      kind: V2SurfaceKind.well,
      borderRadius: V2Radius.md,
      padding: const EdgeInsetsDirectional.symmetric(
        horizontal: kV2HomeUpNextPaddingH,
        vertical: kV2HomeUpNextPaddingV,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(bottom: 2.0),
            child: Text(
              overline,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.typography.overline.copyWith(
                color: tokens.textTertiary,
              ),
            ),
          ),
          for (var i = 0; i < state.upNext.length; i++) ...[
            if (i > 0) const SizedBox(height: V2Space.s1),
            _UpNextRow(
              item: state.upNext[i],
              coversDirectory: coversDirectory,
              onTap: state.upNext[i].queueIndex != null && onUpNextTap != null
                  ? () => onUpNextTap!(state.upNext[i])
                  : null,
            ),
          ],
        ],
      ),
    );
  }
}

class _UpNextRow extends StatefulWidget {
  final HomeUpNextItem item;
  final String? coversDirectory;
  final VoidCallback? onTap;

  const _UpNextRow({
    required this.item,
    this.coversDirectory,
    this.onTap,
  });

  @override
  State<_UpNextRow> createState() => _UpNextRowState();
}

class _UpNextRowState extends State<_UpNextRow> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final artist = context.displayArtist(widget.item.artist);
    final durationText = widget.item.durationMs > 0
        ? context.formatDurationLocalized(
            Duration(milliseconds: widget.item.durationMs),
          )
        : '';

    final interactive = widget.onTap != null;

    final Widget row = Container(
      height: kV2HomeUpNextRowHeight,
      decoration: BoxDecoration(
        color: (interactive && (_hovered || _focused))
            ? tokens.stateHover
            : tokens.ground.withValues(alpha: 0.0),
        borderRadius: BorderRadius.circular(V2Radius.control),
      ),
      child: Row(
        children: [
          V2Artwork(
            name: widget.item.title,
            size: kV2HomeUpNextCoverSize,
            coverKey: widget.item.coverKey,
            coversDirectory: widget.coversDirectory,
            radiusPreset: V2ArtworkRadius.bar,
            showShadow: true,
          ),
          const SizedBox(width: V2Space.s3),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                BidiText(
                  widget.item.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.typography.bodyL.copyWith(
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
                if (artist.isNotEmpty)
                  BidiText(
                    artist,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.typography.bodyS.copyWith(
                      color: tokens.textSecondary,
                    ),
                  ),
              ],
            ),
          ),
          if (durationText.isNotEmpty) ...[
            const SizedBox(width: V2Space.s3),
            Directionality(
              textDirection: TextDirection.ltr,
              child: Text(
                durationText,
                maxLines: 1,
                softWrap: false,
                style: tokens.typography.bodyS.copyWith(
                  color: tokens.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ],
      ),
    );

    if (!interactive) return row;

    return Semantics(
      button: true,
      label: widget.item.title,
      child: MouseRegion(
        cursor: SystemMouseCursors.basic,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: FocusableActionDetector(
          mouseCursor: SystemMouseCursors.basic,
          onFocusChange: (v) => setState(() => _focused = v),
          actions: <Type, Action<Intent>>{
            ActivateIntent: CallbackAction<ActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
            ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
              onInvoke: (_) {
                widget.onTap?.call();
                return null;
              },
            ),
          },
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onTap,
            child: row,
          ),
        ),
      ),
    );
  }
}

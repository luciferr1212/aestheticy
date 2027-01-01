import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../features/lyrics/lyrics_models.dart';
import '../../features/side_panel/lyrics_panel_controller.dart';
import '../../ui/l10n/app_strings.dart';
import '../../ui/l10n/number_format.dart';
import '../components/v2_badges.dart';
import '../components/v2_chip_and_tabs.dart';
import '../patterns/v2_empty_error.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';

/// Compact Lyrics tab body for [V2SidePanel] (`PanelStates.dc.html`,
/// `stage6-04` §4b, `stage6-11` §2).
///
/// Reuses [LyricsPanelController]'s line/word listenables without running a
/// ticker while paused. Renders every state drawn in `PanelStates.dc.html`:
/// loading, off, notFound, instrumental, error, unsynced, and synced
/// (line-level and word-by-word) with soft top/bottom fade, click-to-seek,
/// manual scroll pause + Sync resume chip, source badge, and timing offset
/// badge.
class V2LyricsPanelTab extends StatefulWidget {
  /// Lyrics panel state controller.
  final LyricsPanelController controller;

  /// Creates a [V2LyricsPanelTab].
  const V2LyricsPanelTab({
    super.key,
    required this.controller,
  });

  @override
  State<V2LyricsPanelTab> createState() => _V2LyricsPanelTabState();
}

class _V2LyricsPanelTabState extends State<V2LyricsPanelTab> {
  final ScrollController _scrollController = ScrollController();
  final Map<int, GlobalKey> _lineKeys = {};

  @override
  void initState() {
    super.initState();
    widget.controller.activeLineListenable.addListener(_onActiveLineChanged);
    widget.controller.scrollToActiveLineSignal
        .addListener(_onScrollToActiveLine);
  }

  @override
  void didUpdateWidget(covariant V2LyricsPanelTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.activeLineListenable
          .removeListener(_onActiveLineChanged);
      oldWidget.controller.scrollToActiveLineSignal
          .removeListener(_onScrollToActiveLine);
      widget.controller.activeLineListenable.addListener(_onActiveLineChanged);
      widget.controller.scrollToActiveLineSignal
          .addListener(_onScrollToActiveLine);
    }
  }

  @override
  void dispose() {
    widget.controller.activeLineListenable.removeListener(_onActiveLineChanged);
    widget.controller.scrollToActiveLineSignal
        .removeListener(_onScrollToActiveLine);
    _scrollController.dispose();
    super.dispose();
  }

  void _onActiveLineChanged() {
    if (!mounted || !widget.controller.isActivelyFollowing) return;
    _scrollToLine(widget.controller.activeLineListenable.value);
  }

  void _onScrollToActiveLine() {
    if (!mounted) return;
    _scrollToLine(widget.controller.activeLineListenable.value);
  }

  void _scrollToLine(int index) {
    if (index < 0 || !_scrollController.hasClients) return;
    final ctx = _lineKeys[index]?.currentContext;
    if (ctx == null) return;
    final duration = widget.controller.reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 420);
    unawaited(
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.38,
        duration: duration,
        curve: Curves.easeInOut,
      ),
    );
  }

  String _sourceLabel(BuildContext context, LyricsSourceOrigin source) {
    return switch (source) {
      LyricsSourceOrigin.local => context.t('lyrics.source.local'),
      LyricsSourceOrigin.embedded => context.t('lyrics.source.embedded'),
      LyricsSourceOrigin.lrclib => context.t('lyrics.source.lrclib'),
    };
  }

  String _formatOffset(BuildContext context, int offsetMs) {
    final seconds = offsetMs / 1000.0;
    final sign = seconds > 0 ? '+' : '';
    final formatted = '$sign${seconds.toStringAsFixed(1)}';
    final localized = localizeDigits(
      formatted,
      arabicIndic: context.usesArabicIndicDigits,
    );
    return context.t('lyrics.sync.secondsFormat', args: {'value': localized});
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);

    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final status = widget.controller.status;

        switch (status) {
          case LyricsPanelStatus.loading:
            return const _V2LyricsSkeleton(
              key: Key('v2_lyrics_state_loading'),
            );
          case LyricsPanelStatus.off:
            return Center(
              key: const Key('v2_lyrics_state_off'),
              child: V2EmptyState.compact(
                icon: Icons.lyrics_outlined,
                title: context.t('lyrics.title'),
                description: context.t('lyrics.state.off'),
              ),
            );
          case LyricsPanelStatus.notFound:
            return Center(
              key: const Key('v2_lyrics_state_not_found'),
              child: V2EmptyState.compact(
                icon: Icons.mic_none_rounded,
                title: context.t('lyrics.state.notFound'),
                description: context.t('lyrics.notSynced'),
                actionLabel: context.t('lyrics.retry'),
                actionIcon: Icons.refresh_rounded,
                onAction: widget.controller.retry,
              ),
            );
          case LyricsPanelStatus.instrumental:
            return Center(
              key: const Key('v2_lyrics_state_instrumental'),
              child: V2EmptyState.compact(
                icon: Icons.music_note_rounded,
                title: context.t('lyrics.state.instrumental'),
                description: context.t('lyrics.title'),
              ),
            );
          case LyricsPanelStatus.error:
            return Center(
              key: const Key('v2_lyrics_state_error'),
              child: V2ErrorState.compact(
                title: context.t('lyrics.state.error'),
                message: context.t('lyrics.state.notFound'),
                retryLabel: context.t('lyrics.retry'),
                onRetry: widget.controller.retry,
              ),
            );
          case LyricsPanelStatus.unsynced:
            return _buildUnsynced(context, tokens);
          case LyricsPanelStatus.synced:
            return _buildSynced(context, tokens);
        }
      },
    );
  }

  Widget _buildMetaStrip(BuildContext context, V2ThemeTokens tokens) {
    final source = widget.controller.source;
    final showOffset = widget.controller.showTimingOffsetBadge;
    if (source == null && !showOffset) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        V2Space.s3,
        0.0,
        V2Space.s3,
        V2Space.s2,
      ),
      child: Wrap(
        spacing: V2Space.s2,
        runSpacing: V2Space.s1,
        children: [
          if (source != null)
            V2Badge(
              key: const Key('v2_lyrics_source_badge'),
              label: _sourceLabel(context, source),
            ),
          if (showOffset)
            V2Badge.stopAfter(
              key: const Key('v2_lyrics_timing_offset_badge'),
              label: _formatOffset(context, widget.controller.offsetMs),
            ),
        ],
      ),
    );
  }

  Widget _buildUnsynced(BuildContext context, V2ThemeTokens tokens) {
    final lines = widget.controller.document?.lines ?? const <LyricsLine>[];

    return Column(
      key: const Key('v2_lyrics_state_unsynced'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(
            V2Space.s3,
            V2Space.s1,
            V2Space.s3,
            V2Space.s2,
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.t('lyrics.notSynced').toUpperCase(),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.typography.overline.copyWith(
                    color: tokens.textTertiary,
                  ),
                ),
              ),
              if (widget.controller.source != null)
                V2Badge(
                  key: const Key('v2_lyrics_source_badge'),
                  label: _sourceLabel(context, widget.controller.source!),
                ),
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsetsDirectional.fromSTEB(
              V2Space.s3,
              V2Space.s2,
              V2Space.s3,
              V2Space.s6,
            ),
            itemCount: lines.length,
            itemBuilder: (context, index) {
              final line = lines[index];
              if (line.text.trim().isEmpty) {
                return const SizedBox(height: 14.0);
              }
              return Padding(
                padding: const EdgeInsetsDirectional.only(bottom: 4.0),
                child: BidiText(
                  line.text,
                  style: tokens.typography.bodyL.copyWith(
                    fontSize: 16.0,
                    height: 26.0 / 16.0,
                    fontWeight: FontWeight.w600,
                    color: tokens.textPrimary,
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildSynced(BuildContext context, V2ThemeTokens tokens) {
    final doc = widget.controller.document;
    final lines = doc?.lines ?? const <LyricsLine>[];

    return Column(
      key: const Key('v2_lyrics_state_synced'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildMetaStrip(context, tokens),
        Expanded(
          child: Stack(
            children: [
              NotificationListener<UserScrollNotification>(
                onNotification: (notification) {
                  widget.controller.onUserScroll();
                  return false;
                },
                child: ShaderMask(
                  shaderCallback: (bounds) => LinearGradient(
                    begin: AlignmentDirectional.topCenter,
                    end: AlignmentDirectional.bottomCenter,
                    colors: [
                      tokens.ground.withValues(alpha: 0.0),
                      tokens.ground,
                      tokens.ground,
                      tokens.ground.withValues(alpha: 0.0),
                    ],
                    stops: const [0.0, 0.08, 0.92, 1.0],
                  ).createShader(
                    bounds,
                    textDirection: Directionality.of(context),
                  ),
                  blendMode: BlendMode.dstIn,
                  child: ValueListenableBuilder<int>(
                    valueListenable: widget.controller.activeLineListenable,
                    builder: (context, activeLine, _) {
                      return ListView.separated(
                        key: const Key('v2_lyrics_synced_list'),
                        controller: _scrollController,
                        padding: const EdgeInsetsDirectional.fromSTEB(
                          V2Space.s3,
                          28.0,
                          V2Space.s3,
                          48.0,
                        ),
                        itemCount: lines.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: 22.0),
                        itemBuilder: (context, index) {
                          final line = lines[index];
                          final lineKey = _lineKeys.putIfAbsent(
                            index,
                            GlobalKey.new,
                          );
                          final isActive = index == activeLine;
                          final distance = activeLine < 0
                              ? 1
                              : (index - activeLine).abs();
                          final opacity = switch (distance) {
                            0 => 1.0,
                            1 => 0.55,
                            2 => 0.35,
                            _ => 0.22,
                          };

                          return _V2SyncedLyricLine(
                            key: lineKey,
                            line: line,
                            isActive: isActive,
                            opacity: opacity,
                            wordHighlightEnabled:
                                widget.controller.isWordHighlightEnabled,
                            activeWordListenable:
                                widget.controller.activeWordListenable,
                            wordProgressListenable:
                                widget.controller.wordProgressListenable,
                            onTap: () => unawaited(
                              widget.controller.seekToLine(line),
                            ),
                          );
                        },
                      );
                    },
                  ),
                ),
              ),
              if (widget.controller.isAutoFollowPaused)
                PositionedDirectional(
                  bottom: V2Space.s3,
                  start: 0.0,
                  end: 0.0,
                  child: Center(
                    child: V2Chip(
                      key: const Key('v2_lyrics_sync_chip'),
                      label: context.t('sidePanel.lyricsResumeSync'),
                      selected: true,
                      onPressed: widget.controller.resumeAutoFollow,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _V2SyncedLyricLine extends StatelessWidget {
  final LyricsLine line;
  final bool isActive;
  final double opacity;
  final bool wordHighlightEnabled;
  final ValueListenable<int> activeWordListenable;
  final ValueListenable<double> wordProgressListenable;
  final VoidCallback onTap;

  const _V2SyncedLyricLine({
    super.key,
    required this.line,
    required this.isActive,
    required this.opacity,
    required this.wordHighlightEnabled,
    required this.activeWordListenable,
    required this.wordProgressListenable,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final baseStyle = tokens.typography.title.copyWith(
      fontSize: 22.0,
      height: 28.0 / 22.0,
      fontWeight: FontWeight.w800,
      letterSpacing: -0.33,
      color: tokens.textPrimary,
    );

    final words = line.words;
    final useWords = isActive &&
        wordHighlightEnabled &&
        words != null &&
        words.isNotEmpty;

    Widget content;
    if (useWords) {
      content = ListenableBuilder(
        listenable: Listenable.merge([
          activeWordListenable,
          wordProgressListenable,
        ]),
        builder: (context, _) {
          final activeWord = activeWordListenable.value;
          return Text.rich(
            TextSpan(
              children: [
                for (var i = 0; i < words.length; i++) ...[
                  if (i > 0) const TextSpan(text: ' '),
                  TextSpan(
                    text: words[i].text,
                    style: baseStyle.copyWith(
                      color: i <= activeWord
                          ? tokens.accentText
                          : tokens.textPrimary.withValues(
                              alpha: V2ComponentTokens.unavailableOpacity,
                            ),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
      );
    } else {
      content = BidiText(line.text, style: baseStyle);
    }

    return Semantics(
      button: true,
      selected: isActive,
      label: line.text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Opacity(
          opacity: opacity,
          child: content,
        ),
      ),
    );
  }
}

class _V2LyricsSkeleton extends StatelessWidget {
  const _V2LyricsSkeleton({super.key});

  static const List<double> _widthFactors = [0.82, 0.68, 0.90, 0.74, 0.62, 0.78];

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(
        V2Space.s3,
        28.0,
        V2Space.s3,
        V2Space.s4,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < _widthFactors.length; i++) ...[
            if (i > 0) const SizedBox(height: 22.0),
            FractionallySizedBox(
              widthFactor: _widthFactors[i],
              child: Container(
                height: 24.0,
                decoration: BoxDecoration(
                  color: tokens.surface2,
                  borderRadius: BorderRadius.circular(V2Radius.control),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

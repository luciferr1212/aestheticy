import 'dart:io';

import 'package:flutter/material.dart';

import '../../diagnostics/app_logger.dart';
import '../../library/cover_cache.dart';
import '../theme/v2_theme_extension.dart';
import '../tokens/generated/v2_tokens.g.dart';
import '../tokens/v2_placeholder_palette.dart';

/// Cover corner radius presets sourced from `radius` tokens and boards.
enum V2ArtworkRadius {
  /// Grid & hero album covers (`radius.cover.grid` = 12).
  grid(V2Radius.coverGrid),

  /// Compact list rows (`radius.xs` = 6; `radius.cover.note`: row 40 = 6).
  row(V2Radius.xs),

  /// Player bar artwork (`radius.control` = 8; `radius.cover.note`: bar 52 = 8).
  bar(V2Radius.control),

  /// Circular avatar/artwork variant for artists (`Artist.dc.html`).
  round(V2Radius.full);

  /// Radius value in logical pixels.
  final double value;

  const V2ArtworkRadius(this.value);
}

/// Cover artwork component backed by [CoverCache] with deterministic flat muted
/// placeholder tiles and initials fallback.
///
/// Never performs synchronous file I/O or image decoding inside [build]:
/// cover existence is checked asynchronously with stale-request guarding and
/// image bytes are decoded off-thread by Flutter's `ImageProvider` using
/// device-pixel-scaled `cacheWidth`/`cacheHeight`.
class V2Artwork extends StatefulWidget {
  /// Optional [CoverCache] key.
  final String? coverKey;

  /// Name (album, track, or artist) hashed for placeholder colour & initials.
  final String name;

  /// Square width & height in logical pixels.
  final double size;

  /// Corner radius preset (`grid` 12, `row` 6, `bar` 8, or `round` for artists).
  final V2ArtworkRadius radiusPreset;

  /// Optional explicit radius override (e.g. `V2Radius.lg` for full-screen 440 cover).
  final double? customRadius;

  /// Whether to paint the static `e2` elevation shadow beneath the cover.
  final bool showShadow;

  /// Optional covers directory override (used in tests; never touches real support dir).
  final String? coversDirectory;

  /// Optional direct [ImageProvider] override (takes precedence over [coverKey]).
  final ImageProvider? imageProvider;

  /// Optional accessibility label.
  final String? semanticLabel;

  /// Creates a [V2Artwork].
  const V2Artwork({
    super.key,
    required this.name,
    required this.size,
    this.coverKey,
    this.radiusPreset = V2ArtworkRadius.grid,
    this.customRadius,
    this.showShadow = true,
    this.coversDirectory,
    this.imageProvider,
    this.semanticLabel,
  });

  /// Convenience constructor for circular artist avatars/tiles.
  const V2Artwork.round({
    super.key,
    required this.name,
    required this.size,
    this.coverKey,
    this.showShadow = true,
    this.coversDirectory,
    this.imageProvider,
    this.semanticLabel,
  })  : radiusPreset = V2ArtworkRadius.round,
        customRadius = null;

  @override
  State<V2Artwork> createState() => _V2ArtworkState();
}

class _V2ArtworkState extends State<V2Artwork> {
  File? _coverFile;

  @override
  void initState() {
    super.initState();
    _resolveCoverPath();
  }

  @override
  void didUpdateWidget(covariant V2Artwork oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.coverKey != widget.coverKey ||
        oldWidget.coversDirectory != widget.coversDirectory ||
        oldWidget.imageProvider != widget.imageProvider) {
      _resolveCoverPath();
    }
  }

  /// Resolves the candidate cache file path without any synchronous file I/O
  /// or synchronous image decoding; `Image.file` performs reading & decoding
  /// asynchronously and falls back to the placeholder via `frameBuilder` and
  /// `errorBuilder` when missing or unreadable.
  void _resolveCoverPath() {
    if (widget.imageProvider != null) {
      _coverFile = null;
      return;
    }
    final key = widget.coverKey;
    if (key == null || key.isEmpty) {
      _coverFile = null;
      return;
    }
    try {
      _coverFile = File(
        CoverCache.pathFor(key, coversDirectory: widget.coversDirectory),
      );
    } catch (e, st) {
      // ignore-silent: uninitialized cover cache falls back cleanly to placeholder tile
      AppLogger.instance.debug('V2Artwork', 'Cover path lookup failed', e, st);
      _coverFile = null;
    }
  }

  double get _effectiveRadius {
    if (widget.radiusPreset == V2ArtworkRadius.round) {
      return widget.size * 0.5;
    }
    return widget.customRadius ?? widget.radiusPreset.value;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = V2ThemeTokens.of(context);
    final radius = _effectiveRadius;
    final isRound = widget.radiusPreset == V2ArtworkRadius.round;
    final borderRadius = BorderRadius.circular(radius);
    final dpr = MediaQuery.maybeDevicePixelRatioOf(context) ?? 1.0;
    final decodePx = (widget.size * dpr).round().clamp(32, 1024);

    final Widget placeholder = _buildPlaceholder(tokens);
    Widget content;

    if (widget.imageProvider != null) {
      content = Image(
        image: ResizeImage.resizeIfNeeded(
          decodePx,
          decodePx,
          widget.imageProvider!,
        ),
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        frameBuilder: (_, child, frame, wasSync) =>
            (wasSync || frame != null) ? child : placeholder,
        errorBuilder: (_, _, _) => placeholder,
      );
    } else if (_coverFile != null) {
      content = Image.file(
        _coverFile!,
        width: widget.size,
        height: widget.size,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        cacheWidth: decodePx,
        cacheHeight: decodePx,
        frameBuilder: (_, child, frame, wasSync) =>
            (wasSync || frame != null) ? child : placeholder,
        errorBuilder: (_, _, _) => placeholder,
      );
    } else {
      content = placeholder;
    }

    // 1 px inset light edge over cover art (rules §3.6: no gloss sheen overlay).
    content = Stack(
      fit: StackFit.expand,
      children: [
        content,
        IgnorePointer(
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: isRound ? BoxShape.circle : BoxShape.rectangle,
              borderRadius: isRound ? null : borderRadius,
              border: Border.all(color: tokens.borderDefault, width: 1.0),
            ),
          ),
        ),
      ],
    );

    final Widget clipped = isRound
        ? ClipOval(child: content)
        : ClipRRect(borderRadius: borderRadius, child: content);

    final Widget framed = Container(
      width: widget.size,
      height: widget.size,
      decoration: BoxDecoration(
        shape: isRound ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: isRound ? null : borderRadius,
        boxShadow: widget.showShadow ? tokens.elevation2.shadows : const [],
      ),
      child: clipped,
    );

    if (widget.semanticLabel != null) {
      return Semantics(
        image: true,
        label: widget.semanticLabel,
        child: framed,
      );
    }
    return framed;
  }

  Widget _buildPlaceholder(V2ThemeTokens tokens) {
    final bgColor = V2PlaceholderPalette.colorForName(widget.name);
    final initials = V2PlaceholderPalette.extractInitials(widget.name);
    final fontSize = (widget.size *
            V2ComponentTokens.placeholderArtInitialsSizeFraction)
        .clamp(11.0, 96.0);

    return ColoredBox(
      color: bgColor,
      child: Center(
        child: initials.isNotEmpty
            ? Text(
                initials,
                maxLines: 1,
                softWrap: false,
                style: tokens.typography.display.copyWith(
                  fontSize: fontSize,
                  height: 1.0,
                  fontWeight: V2ComponentTokens.placeholderArtWeight,
                  letterSpacing: tokens.typography.uppercaseOverline
                      ? fontSize * V2ComponentTokens.placeholderArtTrackingEm
                      : 0.0,
                  color: V2PlaceholderPalette.initialsInk,
                ),
              )
            : Icon(
                Icons.music_note_rounded,
                size: (widget.size * 0.42).clamp(14.0, 64.0),
                color: V2PlaceholderPalette.initialsInk,
              ),
      ),
    );
  }
}

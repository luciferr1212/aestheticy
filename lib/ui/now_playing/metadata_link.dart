import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../diagnostics/app_logger.dart';
import '../../library/album_identity.dart';
import '../../library/artist_splitter.dart';
import '../../library/library_repository.dart';
import '../../library/models.dart';
import '../../library/text_normalizer.dart';
import '../artist_names/artist_name_scope.dart';
import '../l10n/app_strings.dart';
import '../library/library_data_cache.dart';
import '../settings/app_shortcuts.dart';
import '../shell/app_navigator.dart';
import '../theme/app_colors.dart';

/// Interactive link for track metadata (artist, album) with subtle underline on hover,
/// pointer cursor, keyboard focus, and accessibility semantics.
class MetadataLink extends StatefulWidget {
  /// The displayed text string.
  final String text;

  /// Base text style.
  final TextStyle style;

  /// Action when tapped or activated. If null, renders as non-interactive plain text.
  final VoidCallback? onTap;

  /// Accessibility semantic label.
  final String? semanticLabel;

  /// Optional text direction (defaults to detected direction).
  final TextDirection? textDirection;

  /// Text alignment.
  final TextAlign textAlign;

  /// Text overflow handling.
  final TextOverflow overflow;

  /// Maximum line count.
  final int maxLines;

  /// Whether reduce motion is enabled (skips underline fade duration).
  final bool reduceMotion;

  /// Creates a [MetadataLink].
  const MetadataLink({
    super.key,
    required this.text,
    required this.style,
    this.onTap,
    this.semanticLabel,
    this.textDirection,
    this.textAlign = TextAlign.start,
    this.overflow = TextOverflow.ellipsis,
    this.maxLines = 1,
    this.reduceMotion = false,
  });

  @override
  State<MetadataLink> createState() => _MetadataLinkState();
}

class _MetadataLinkState extends State<MetadataLink> {
  bool _isHovered = false;
  bool _isFocused = false;

  void _handleTap() {
    widget.onTap?.call();
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (widget.onTap == null) return KeyEventResult.ignored;
    if (event is KeyDownEvent && (isEnterKey(event) || isSpaceKey(event))) {
      _handleTap();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  @override
  Widget build(BuildContext context) {
    final effectiveDir = widget.textDirection ?? textDirectionFor(widget.text);

    if (widget.onTap == null) {
      return Text(
        widget.text,
        maxLines: widget.maxLines,
        overflow: widget.overflow,
        textAlign: widget.textAlign,
        textDirection: effectiveDir,
        style: widget.style,
      );
    }

    final active = _isHovered || _isFocused;
    final baseColor = widget.style.color ?? AppColors.textSecondary;
    final activeColor =
        Color.lerp(baseColor, AppColors.accent, 0.35) ?? AppColors.accent;
    final effectiveColor = active ? activeColor : baseColor;

    final linkStyle = widget.style.copyWith(
      color: effectiveColor,
      decoration: active ? TextDecoration.underline : TextDecoration.none,
      decorationColor:
          active ? effectiveColor.withValues(alpha: 0.6) : null,
      decorationThickness: active ? 1.0 : null,
    );

    return Focus(
      onFocusChange: (f) => setState(() => _isFocused = f),
      onKeyEvent: _handleKeyEvent,
      child: Semantics(
        button: true,
        label: widget.semanticLabel ?? widget.text,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _isHovered = true),
          onExit: (_) => setState(() => _isHovered = false),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _handleTap,
            child: AnimatedDefaultTextStyle(
              duration: widget.reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 140),
              curve: Curves.easeOut,
              style: linkStyle,
              child: Text(
                widget.text,
                maxLines: widget.maxLines,
                overflow: widget.overflow,
                textAlign: widget.textAlign,
                textDirection: effectiveDir,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Helper functions for navigating to artist and album pages from metadata links.
abstract final class MetadataNavHelper {
  /// Opens album detail from track metadata, resolving the matching
  /// [AlbumSummary] by [AlbumIdentity] from [LibraryDataCache] or [repository]
  /// so same-named albums by different artists never merge.
  static Future<void> openAlbum({
    BuildContext? context,
    required AppNavigator navigator,
    required String albumTitle,
    String? albumArtist,
    String? artist,
    String? coverKey,
    int? year,
    String? trackPath,
    Track? track,
    LibraryDataCache? dataCache,
    LibraryRepository? repository,
    bool leaveFullScreenFirst = false,
  }) async {
    final trimmed = (track?.album ?? albumTitle).trim();
    if (trimmed.isEmpty) return;

    final effAlbumArtist = track?.albumArtist ?? albumArtist;
    final effArtist = track?.artist ?? artist;
    final effCoverKey = track?.coverKey ?? coverKey;
    final effYear = track?.year ?? year;
    final effTrackPath = track?.path ?? trackPath;

    final targetKey = AlbumIdentity.key(
      album: trimmed,
      albumArtist: effAlbumArtist,
      artist: effArtist,
      trackPath: effTrackPath,
    );

    final cache = dataCache ??
        (context != null ? LibraryDataCacheScope.maybeOf(context) : null);
    final repo = repository ?? cache?.repository;

    AlbumSummary? resolved;
    final cachedAlbums = cache?.albums;
    if (cachedAlbums != null) {
      for (final a in cachedAlbums) {
        if (AlbumIdentity.forSummary(a) == targetKey) {
          resolved = a;
          break;
        }
      }
    }

    if (resolved == null && repo != null) {
      try {
        final albums = await repo.listAlbums();
        for (final a in albums) {
          if (AlbumIdentity.forSummary(a) == targetKey) {
            resolved = a;
            break;
          }
        }
      } catch (e, st) {
        AppLogger.instance.warn(
          'MetadataNav',
          'Failed resolving album summary for "$trimmed"',
          e,
          st,
        );
      }
    }

    if (resolved == null) {
      final hasAlbumArtist =
          effAlbumArtist != null && effAlbumArtist.trim().isNotEmpty;
      final hasArtist = effArtist != null && effArtist.trim().isNotEmpty;
      final displayArtist = hasAlbumArtist
          ? effAlbumArtist.trim()
          : (hasArtist ? effArtist.trim() : null);
      resolved = AlbumSummary(
        identityKey: targetKey,
        album: trimmed,
        albumArtist: hasAlbumArtist ? effAlbumArtist.trim() : null,
        displayArtist: displayArtist,
        year: effYear,
        trackCount: 0,
        coverKey: effCoverKey,
      );
    }

    if (leaveFullScreenFirst) {
      navigator.goBack();
    }
    navigator.openAlbumDetail(trimmed, album: resolved);
  }

  static LibraryRepository? _cachedRulesRepo;
  static int? _cachedRulesRevision;
  static Set<String> _cachedNoSplitKeys = const {};
  static Map<String, String> _cachedResolvedAliases = const {};
  static Map<String, String> _cachedCanonicalNames = const {};

  static Future<({
    Set<String> noSplitKeys,
    Map<String, String> resolvedAliases,
    Map<String, String> canonicalNames,
  })> _loadArtistRules(LibraryRepository? repo, LibraryDataCache? cache) async {
    if (repo == null) {
      return (
        noSplitKeys: const <String>{},
        resolvedAliases: const <String, String>{},
        canonicalNames: const <String, String>{},
      );
    }
    final revision = cache?.revision;
    if (revision != null &&
        identical(_cachedRulesRepo, repo) &&
        _cachedRulesRevision == revision) {
      return (
        noSplitKeys: _cachedNoSplitKeys,
        resolvedAliases: _cachedResolvedAliases,
        canonicalNames: _cachedCanonicalNames,
      );
    }

    Set<String> noSplitKeys = const {};
    final rawAliases = <String, String>{};
    final canonicalNames = <String, String>{};
    try {
      final noSplits = await repo.listNoSplit();
      noSplitKeys = noSplits.map((e) => e.artistKey).toSet();
      final aliases = await repo.listAliases();
      for (final a in aliases) {
        rawAliases[a.aliasKey] = a.canonicalKey;
        canonicalNames[a.canonicalKey] = a.canonicalName;
      }
    } catch (e, st) {
      AppLogger.instance.warn(
        'MetadataNav',
        'Failed loading artist no-split/alias rules',
        e,
        st,
      );
    }

    final resolvedAliases = <String, String>{};
    for (final aliasKey in rawAliases.keys) {
      var current = aliasKey;
      final visited = <String>{current};
      while (rawAliases.containsKey(current)) {
        final next = rawAliases[current]!;
        if (!visited.add(next)) break;
        current = next;
      }
      resolvedAliases[aliasKey] = current;
    }

    if (revision != null) {
      _cachedRulesRepo = repo;
      _cachedRulesRevision = revision;
      _cachedNoSplitKeys = noSplitKeys;
      _cachedResolvedAliases = resolvedAliases;
      _cachedCanonicalNames = canonicalNames;
    }

    return (
      noSplitKeys: noSplitKeys,
      resolvedAliases: resolvedAliases,
      canonicalNames: canonicalNames,
    );
  }

  static ArtistSummary _resolveArtistSummary(
    String key,
    String fallbackName,
    Map<String, String> canonicalNames,
    LibraryDataCache? cache,
  ) {
    final cachedArtists = cache?.artists;
    if (cachedArtists != null) {
      for (final a in cachedArtists) {
        if (a.key == key) return a;
      }
    }
    return ArtistSummary(
      key: key,
      name: canonicalNames[key] ?? fallbackName,
      albumCount: 0,
      trackCount: 0,
    );
  }

  /// Opens artist detail or displays multi-artist choice menu, honouring
  /// user no-split rules and merged artist aliases.
  static Future<void> openArtist({
    required BuildContext context,
    required AppNavigator navigator,
    required String rawArtist,
    LibraryDataCache? dataCache,
    LibraryRepository? repository,
    bool leaveFullScreenFirst = false,
  }) async {
    final trimmed = rawArtist.trim();
    if (trimmed.isEmpty) return;

    final cache = dataCache ?? LibraryDataCacheScope.maybeOf(context);
    final repo = repository ?? cache?.repository;
    final rules = await _loadArtistRules(repo, cache);
    if (!context.mounted) return;

    String resolveAlias(String key) => rules.resolvedAliases[key] ?? key;

    final splits = ArtistSplitter.split(
      trimmed,
      noSplitKeys: rules.noSplitKeys,
      resolveAlias: resolveAlias,
    );
    if (splits.isEmpty) {
      final key = resolveAlias(TextNormalizer.normalize(trimmed));
      final summary = _resolveArtistSummary(
        key,
        trimmed,
        rules.canonicalNames,
        cache,
      );
      if (leaveFullScreenFirst) {
        navigator.goBack();
      }
      navigator.openArtistDetail(key, artist: summary);
      return;
    }

    if (splits.length == 1) {
      final single = splits.first;
      final summary = _resolveArtistSummary(
        single.key,
        single.name,
        rules.canonicalNames,
        cache,
      );
      if (leaveFullScreenFirst) {
        navigator.goBack();
      }
      navigator.openArtistDetail(single.key, artist: summary);
      return;
    }

    // Multi-artist collaboration: show picker menu
    final renderBox = context.findRenderObject() as RenderBox?;
    final rect = renderBox != null
        ? renderBox.localToGlobal(Offset.zero) & renderBox.size
        : Rect.zero;

    final selected = await showMenu<SplitArtist>(
      context: context,
      position: RelativeRect.fromRect(
        rect,
        Offset.zero & MediaQuery.sizeOf(context),
      ),
      items: splits.map((sa) {
        final effectiveName = rules.canonicalNames[sa.key] ?? sa.name;
        final displayName = context.displayArtist(effectiveName);
        return PopupMenuItem<SplitArtist>(
          value: sa,
          child: BidiText(displayName),
        );
      }).toList(),
    );

    if (selected != null) {
      final summary = _resolveArtistSummary(
        selected.key,
        selected.name,
        rules.canonicalNames,
        cache,
      );
      if (leaveFullScreenFirst) {
        navigator.goBack();
      }
      navigator.openArtistDetail(selected.key, artist: summary);
    }
  }
}

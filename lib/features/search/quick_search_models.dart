import '../../library/models.dart';

/// Lifecycle status for [QuickSearchController].
enum QuickSearchStatus {
  /// Query is empty; show prompt hint.
  idle,

  /// Active query is in flight.
  loading,

  /// Active query completed with one or more matching results.
  results,

  /// Active query completed with zero matches.
  empty,

  /// Active query failed with an error.
  error,
}

/// Sealed result item for unified keyboard navigation across Artists, Albums,
/// and Tracks in quick search.
sealed class QuickSearchItem {
  const QuickSearchItem();
}

/// Artist result item.
final class QuickSearchArtistItem extends QuickSearchItem {
  /// Matched artist summary.
  final ArtistSummary artist;

  /// Creates a [QuickSearchArtistItem].
  const QuickSearchArtistItem(this.artist);
}

/// Album result item.
final class QuickSearchAlbumItem extends QuickSearchItem {
  /// Matched album summary.
  final AlbumSummary album;

  /// Creates a [QuickSearchAlbumItem].
  const QuickSearchAlbumItem(this.album);
}

/// Track result item.
final class QuickSearchTrackItem extends QuickSearchItem {
  /// Matched track record.
  final Track track;

  /// Creates a [QuickSearchTrackItem].
  const QuickSearchTrackItem(this.track);
}

/// Pure-Dart segment used to highlight matched query text in search rows.
final class QuickSearchHighlightSpan {
  /// Text substring.
  final String text;

  /// Whether this segment matched the active search query.
  final bool isMatch;

  /// Creates a [QuickSearchHighlightSpan].
  const QuickSearchHighlightSpan(this.text, {required this.isMatch});
}

/// Splits [text] into highlighted/unhighlighted segments matching [query]
/// case-insensitively. Returns a single unhighlighted span when [query] is
/// empty or not found directly.
List<QuickSearchHighlightSpan> splitQuickSearchHighlight(
  String text,
  String query,
) {
  final trimmed = query.trim();
  if (text.isEmpty || trimmed.isEmpty) {
    return [QuickSearchHighlightSpan(text, isMatch: false)];
  }

  final lowerText = text.toLowerCase();
  final lowerQuery = trimmed.toLowerCase();
  final matchIndex = lowerText.indexOf(lowerQuery);
  if (matchIndex < 0) {
    return [QuickSearchHighlightSpan(text, isMatch: false)];
  }

  final endIndex = matchIndex + lowerQuery.length;
  final spans = <QuickSearchHighlightSpan>[];
  if (matchIndex > 0) {
    spans.add(
      QuickSearchHighlightSpan(
        text.substring(0, matchIndex),
        isMatch: false,
      ),
    );
  }
  spans.add(
    QuickSearchHighlightSpan(
      text.substring(matchIndex, endIndex),
      isMatch: true,
    ),
  );
  if (endIndex < text.length) {
    spans.add(
      QuickSearchHighlightSpan(
        text.substring(endIndex),
        isMatch: false,
      ),
    );
  }
  return spans;
}

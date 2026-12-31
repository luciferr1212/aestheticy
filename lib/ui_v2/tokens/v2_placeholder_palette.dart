import 'dart:ui' show Color;

/// Fixed 8-colour flat muted placeholder palette from
/// `docs/design/specs/stage6-03-library-spec.md` §2 and `Artist.dc.html`.
abstract final class V2PlaceholderPalette {
  /// Eight calm muted tile colours indexed deterministically by name hash.
  static const List<Color> tiles = <Color>[
    Color(0xFF5C6B7A),
    Color(0xFF6B7F6A),
    Color(0xFF8A6A5C),
    Color(0xFF735F78),
    Color(0xFF8A7650),
    Color(0xFF4F7473),
    Color(0xFF85646B),
    Color(0xFF78726A),
  ];

  /// Initials foreground colour (`rgba(255, 255, 255, 0.82)` from `Artist.dc.html`).
  static const Color initialsInk = Color(0xD1FFFFFF);

  /// Computes the deterministic palette index for [name]:
  /// `h = 0; for each UTF-16 unit c: h = (h * 31 + c) mod 2^32; index = h mod 8`.
  static int indexForName(String name) {
    var h = 0;
    for (var i = 0; i < name.length; i++) {
      h = (h * 31 + name.codeUnitAt(i)) & 0xFFFFFFFF;
    }
    return h % tiles.length;
  }

  /// Returns the deterministic flat muted tile colour for [name].
  static Color colorForName(String name) => tiles[indexForName(name)];

  /// Extracts 1 or 2 initials from [name] for placeholder tiles.
  ///
  /// Returns an empty string when [name] contains no non-whitespace characters.
  static String extractInitials(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return '';
    final parts = trimmed
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '';

    String firstChar(String word) {
      final runes = word.runes;
      if (runes.isEmpty) return '';
      return String.fromCharCode(runes.first).toUpperCase();
    }

    if (parts.length == 1) {
      return firstChar(parts.first);
    }
    return '${firstChar(parts.first)}${firstChar(parts.last)}';
  }
}

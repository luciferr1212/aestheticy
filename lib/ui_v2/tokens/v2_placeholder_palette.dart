import 'dart:ui' show Color;

import 'generated/v2_tokens.g.dart';

/// Fixed 8-colour flat muted placeholder palette sourced from
/// `component.placeholderArt` in `aestheticy-tokens.json`.
abstract final class V2PlaceholderPalette {
  /// Eight calm muted tile colours indexed deterministically by name hash.
  static const List<Color> tiles = V2ComponentTokens.placeholderArtColors;

  /// Initials foreground colour (`rgba(255, 255, 255, 0.82)` from `Artist.dc.html`).
  static const Color initialsInk = V2ComponentTokens.placeholderArtInitialsInk;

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

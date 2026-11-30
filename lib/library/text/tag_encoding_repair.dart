import 'dart:convert';

import 'cp1256_table.dart';

/// Encoding repair strategy applied to a tag string.
enum RepairKind {
  /// No repair needed or uncertain; original text kept untouched.
  none,

  /// Windows-1256 bytes previously decoded as Latin-1 / Windows-1252.
  cp1256,

  /// UTF-8 bytes previously decoded as Latin-1 / Windows-1252 (mojibake).
  utf8,
}

/// Result returned by [TagEncodingRepair.tryRepair].
class RepairResult {
  /// Final text (repaired text when [isRepaired], or original raw text).
  final String text;

  /// Detected encoding repair strategy.
  final RepairKind kind;

  /// Creates a [RepairResult].
  const RepairResult({
    required this.text,
    required this.kind,
  });

  /// Whether the tag text was repaired.
  bool get isRepaired => kind != RepairKind.none;
}

/// Pure heuristic detector and repairer for legacy single-byte and UTF-8
/// mojibake tag encodings misread as ISO-8859-1 / Windows-1252.
///
/// Audio files are never modified; repair is applied solely at library ingestion
/// or query display time and falls back to [RepairKind.none] whenever uncertain.
class TagEncodingRepair {
  TagEncodingRepair._();

  /// Windows-1252 codepoints mapped back to their raw `0x80..0x9F` byte values
  /// when a tag parser decoded raw bytes using CP1252 instead of ISO-8859-1.
  static const Map<int, int> _cp1252SpecialToByte = {
    0x20AC: 0x80, // €
    0x201A: 0x82, // ‚
    0x0192: 0x83, // ƒ
    0x201E: 0x84, // „
    0x2026: 0x85, // …
    0x2020: 0x86, // †
    0x2021: 0x87, // ‡
    0x02C6: 0x88, // ˆ
    0x2030: 0x89, // ‰
    0x0160: 0x8A, // Š
    0x2039: 0x8B, // ‹
    0x0152: 0x8C, // Œ
    0x017D: 0x8E, // Ž
    0x2018: 0x91, // ‘
    0x2019: 0x92, // ’
    0x201C: 0x93, // “
    0x201D: 0x94, // ”
    0x2022: 0x95, // •
    0x2013: 0x96, // –
    0x2014: 0x97, // —
    0x02DC: 0x98, // ˜
    0x2122: 0x99, // ™
    0x0161: 0x9A, // š
    0x203A: 0x9B, // ›
    0x0153: 0x9C, // œ
    0x017E: 0x9E, // ž
    0x0178: 0x9F, // Ÿ
  };

  /// Attempts to repair [raw] tag text if it matches UTF-8 mojibake or
  /// Windows-1256 bytes decoded as Latin-1 / Windows-1252.
  static RepairResult tryRepair(String raw) {
    if (raw.trim().isEmpty) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }

    final bytes = <int>[];
    var highByteCount = 0;
    var currentHighRun = 0;
    var maxHighRun = 0;
    var asciiLetterCount = 0;

    for (final unit in raw.codeUnits) {
      int? byteValue;
      if (unit >= 0x0000 && unit <= 0x00FF) {
        byteValue = unit;
      } else {
        byteValue = _cp1252SpecialToByte[unit];
      }

      // Any character outside single-byte Latin-1/CP1252 (e.g. real Arabic,
      // Japanese, Turkish ğ/ş/ı/İ, Cyrillic) is returned untouched.
      if (byteValue == null) {
        return RepairResult(text: raw, kind: RepairKind.none);
      }

      bytes.add(byteValue);
      if (byteValue >= 0x80) {
        highByteCount++;
        currentHighRun++;
        if (currentHighRun > maxHighRun) {
          maxHighRun = currentHighRun;
        }
      } else {
        currentHighRun = 0;
        if ((byteValue >= 0x41 && byteValue <= 0x5A) ||
            (byteValue >= 0x61 && byteValue <= 0x7A)) {
          asciiLetterCount++;
        }
      }
    }

    if (highByteCount < 3) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }

    // 1. Strict UTF-8 check first (handles "Ã©", "Ã¨", and UTF-8 Arabic read as Latin-1).
    if (_isValidStrictUtf8(bytes)) {
      final decoded = utf8.decode(bytes, allowMalformed: false);
      if (decoded != raw && _containsNonAscii(decoded)) {
        return RepairResult(text: decoded, kind: RepairKind.utf8);
      }
    }

    // 2. CP1256 -> Unicode check.
    // Guard against Western European strings that happen to have >= 3 isolated
    // accented characters (e.g. "Beyoncé & Mötley Crüe", French/German/Spanish titles):
    // genuine CP1256 Arabic words produce runs of consecutive high bytes (>= 2),
    // and mixed Latin + Arabic tags still contain solid Arabic word runs (>= 3).
    if (maxHighRun < 2) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }
    if (asciiLetterCount > 0 && maxHighRun < 3 && highByteCount < asciiLetterCount) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }

    final mappedCodes = <int>[];
    var nonAsciiNonSpace = 0;
    var arabicChars = 0;

    for (final byte in bytes) {
      final codePoint = byte < 0x80 ? byte : kCp1256HighBytes[byte - 0x80];
      if (codePoint == 0xFFFD) {
        return RepairResult(text: raw, kind: RepairKind.none);
      }
      mappedCodes.add(codePoint);
      if (codePoint >= 0x80 && !_isWhitespace(codePoint)) {
        nonAsciiNonSpace++;
        if (codePoint >= 0x0600 && codePoint <= 0x06FF) {
          arabicChars++;
        }
      }
    }

    if (nonAsciiNonSpace == 0 || (arabicChars / nonAsciiNonSpace) < 0.70) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }

    return RepairResult(
      text: String.fromCharCodes(mappedCodes),
      kind: RepairKind.cp1256,
    );
  }

  /// Validates [bytes] strictly per RFC 3629 UTF-8 without throwing exceptions.
  static bool _isValidStrictUtf8(List<int> bytes) {
    var i = 0;
    final len = bytes.length;
    while (i < len) {
      final b0 = bytes[i];
      if (b0 <= 0x7F) {
        i++;
        continue;
      }

      if (b0 >= 0xC2 && b0 <= 0xDF) {
        if (i + 1 >= len) return false;
        final b1 = bytes[i + 1];
        if ((b1 & 0xC0) != 0x80) return false;
        i += 2;
      } else if (b0 >= 0xE0 && b0 <= 0xEF) {
        if (i + 2 >= len) return false;
        final b1 = bytes[i + 1];
        final b2 = bytes[i + 2];
        if ((b1 & 0xC0) != 0x80 || (b2 & 0xC0) != 0x80) return false;
        // Overlong check for 0xE0 and UTF-16 surrogate check for 0xED.
        if (b0 == 0xE0 && b1 < 0xA0) return false;
        if (b0 == 0xED && b1 >= 0xA0) return false;
        i += 3;
      } else if (b0 >= 0xF0 && b0 <= 0xF4) {
        if (i + 3 >= len) return false;
        final b1 = bytes[i + 1];
        final b2 = bytes[i + 2];
        final b3 = bytes[i + 3];
        if ((b1 & 0xC0) != 0x80 ||
            (b2 & 0xC0) != 0x80 ||
            (b3 & 0xC0) != 0x80) {
          return false;
        }
        // Overlong check for 0xF0 and > U+10FFFF check for 0xF4.
        if (b0 == 0xF0 && b1 < 0x90) return false;
        if (b0 == 0xF4 && b1 > 0x8F) return false;
        i += 4;
      } else {
        return false;
      }
    }
    return true;
  }

  static bool _containsNonAscii(String text) {
    for (final unit in text.codeUnits) {
      if (unit >= 0x80) return true;
    }
    return false;
  }

  static bool _isWhitespace(int codePoint) {
    return codePoint == 0x00A0 ||
        codePoint == 0x200B ||
        (codePoint >= 0x2000 && codePoint <= 0x200F);
  }
}

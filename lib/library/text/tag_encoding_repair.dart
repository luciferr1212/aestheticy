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

  /// Common high-frequency Arabic letters required as evidence in CP1256 repair:
  /// ا ل ي م ن و ه ر ب ت ك د ع س ح ف ق ة ى.
  static const Set<int> _commonArabicLetters = {
    0x0627, // ا
    0x0644, // ل
    0x064A, // ي
    0x0645, // م
    0x0646, // ن
    0x0648, // و
    0x0647, // ه
    0x0631, // ر
    0x0628, // ب
    0x062A, // ت
    0x0643, // ك
    0x062F, // د
    0x0639, // ع
    0x0633, // س
    0x062D, // ح
    0x0641, // ف
    0x0642, // ق
    0x0629, // ة
    0x0649, // ى
  };

  /// Minimum fraction of decoded Arabic letters that must belong to [_commonArabicLetters].
  static const double _minCommonArabicRatio = 0.35;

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
    var tokenHasAsciiLetter = false;
    var tokenHasHighByte = false;
    var hasMixedLatinHighToken = false;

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
      if (_isTokenSeparatorByte(byteValue)) {
        tokenHasAsciiLetter = false;
        tokenHasHighByte = false;
      }

      if (byteValue >= 0x80) {
        highByteCount++;
        currentHighRun++;
        if (currentHighRun > maxHighRun) {
          maxHighRun = currentHighRun;
        }
        tokenHasHighByte = true;
      } else {
        currentHighRun = 0;
        if (_isAsciiLetter(byteValue)) {
          asciiLetterCount++;
          tokenHasAsciiLetter = true;
        }
      }

      if (tokenHasAsciiLetter && tokenHasHighByte) {
        hasMixedLatinHighToken = true;
      }
    }

    // Strict UTF-8 check runs whenever >= 2 high bytes exist (e.g. "CafÃ©", "Ã©").
    if (highByteCount < 2) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }

    // 1. Strict UTF-8 check first (handles "Ã©", "CafÃ©", and UTF-8 Arabic read as Latin-1).
    if (_isValidStrictUtf8(bytes)) {
      final decoded = utf8.decode(bytes, allowMalformed: false);
      if (decoded != raw && _containsNonAscii(decoded)) {
        return RepairResult(text: decoded, kind: RepairKind.utf8);
      }
    }

    // 2. CP1256 -> Unicode check (requires >= 3 high bytes).
    // Guard against Western/Nordic strings ("ÆØÅ", "Täällä", "Beyoncé", "Mötley Crüe"):
    // - reject any word/token mixing ASCII Latin letters with high bytes;
    // - require runs of >= 2 consecutive high bytes;
    // - require >= 2 decoded Arabic letters with >= 35% from common Arabic letters;
    // - reject decoded CP1256 outputs that yield Latin letters.
    if (highByteCount < 3 || hasMixedLatinHighToken) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }
    if (maxHighRun < 2) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }
    if (asciiLetterCount > 0 && maxHighRun < 3 && highByteCount < asciiLetterCount) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }

    final mappedCodes = <int>[];
    var nonAsciiNonSpace = 0;
    var arabicChars = 0;
    var arabicLetters = 0;
    var commonArabicLetters = 0;

    for (final byte in bytes) {
      final codePoint = byte < 0x80 ? byte : kCp1256HighBytes[byte - 0x80];
      if (codePoint == 0xFFFD) {
        return RepairResult(text: raw, kind: RepairKind.none);
      }
      // Reject high bytes that decode to Latin letters (e.g. é, ü, ç, Œ).
      if (byte >= 0x80 && _isLatinLetterCodePoint(codePoint)) {
        return RepairResult(text: raw, kind: RepairKind.none);
      }
      mappedCodes.add(codePoint);
      if (codePoint >= 0x80 && !_isWhitespace(codePoint)) {
        nonAsciiNonSpace++;
        if (codePoint >= 0x0600 && codePoint <= 0x06FF) {
          arabicChars++;
          if (_isArabicLetter(codePoint)) {
            arabicLetters++;
            if (_commonArabicLetters.contains(codePoint)) {
              commonArabicLetters++;
            }
          }
        }
      }
    }

    if (nonAsciiNonSpace == 0 || (arabicChars / nonAsciiNonSpace) < 0.70) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }
    if (arabicLetters < 2 ||
        (commonArabicLetters / arabicLetters) < _minCommonArabicRatio) {
      return RepairResult(text: raw, kind: RepairKind.none);
    }

    return RepairResult(
      text: String.fromCharCodes(mappedCodes),
      kind: RepairKind.cp1256,
    );
  }

  static bool _isAsciiLetter(int b) =>
      (b >= 0x41 && b <= 0x5A) || (b >= 0x61 && b <= 0x7A);

  static bool _isTokenSeparatorByte(int b) {
    if (b <= 0x20) return true;
    if (b >= 0x21 && b <= 0x2F) return true;
    if (b >= 0x3A && b <= 0x40) return true;
    if (b >= 0x5B && b <= 0x60) return true;
    if (b >= 0x7B && b <= 0x7E) return true;
    return false;
  }

  static bool _isLatinLetterCodePoint(int cp) =>
      (cp >= 0x00C0 && cp <= 0x024F && cp != 0x00D7 && cp != 0x00F7);

  static bool _isArabicLetter(int cp) =>
      (cp >= 0x0621 && cp <= 0x063A) ||
      (cp >= 0x0641 && cp <= 0x064A) ||
      (cp >= 0x066E && cp <= 0x06D3);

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

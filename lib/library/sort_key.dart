/// Pure Dart multilingual sort-key builder for Latin, Arabic, and numeric text.
///
/// Produces lexicographically comparable keys (`String.compareTo` and SQLite
/// `BINARY` `ORDER BY`) supporting:
/// - Case folding, Latin accent stripping, Arabic tashkeel & tatweel stripping,
///   and Alef variant unification (via [TextNormalizer.normalizeForSort]).
/// - Deliberate preservation of `ي`/`ى` and `ة`/`ه` distinctions in sort keys
///   (those unifications apply to search keys only, not alphabetical sorting).
/// - Arabic-Indic (`٠-٩`) and Persian (`۰-۹`) digits normalized to ASCII `0-9`.
/// - Optional ignoring of leading articles (`"ال"`, `"the"`, `"a"`, `"an"`)
///   without altering display text.
/// - Natural numeric ordering (`"Track 2"` before `"Track 10"`).
/// - Configurable script priority (`latinFirst` vs `arabicFirst`).
library;

import 'package:aestheticy/library/text_normalizer.dart';

/// Preferred script ordering when sorting mixed Latin and Arabic items.
enum SortScriptOrder {
  /// Latin and other non-Arabic letters sort before Arabic letters.
  latinFirst,

  /// Arabic letters sort before Latin and other non-Arabic letters.
  arabicFirst;

  /// Parses a persisted string representation, defaulting to [latinFirst].
  static SortScriptOrder fromName(String? raw) {
    return raw == 'arabicFirst' ? arabicFirst : latinFirst;
  }

  /// Resolves effective script order from `sortScriptOrder` setting and app [language].
  static SortScriptOrder resolve({
    required String? settingValue,
    required String language,
  }) {
    switch (settingValue) {
      case 'latinFirst':
        return SortScriptOrder.latinFirst;
      case 'arabicFirst':
        return SortScriptOrder.arabicFirst;
      case 'followLanguage':
      default:
        return language == 'ar'
            ? SortScriptOrder.arabicFirst
            : SortScriptOrder.latinFirst;
    }
  }
}

/// Pure-Dart sort-key generator and comparator.
abstract final class SortKey {
  static final RegExp _leadingEnglishArticle = RegExp(
    r'^(?:the|an|a)\s+(?=\S)',
  );

  /// Computes a deterministic lexicographical sort key for [input].
  ///
  /// When [ignoreLeadingArticles] is `true`, a leading `"ال"` (bare Alef + Lam
  /// followed by at least one non-space character) or leading English article
  /// (`the`, `a`, `an` followed by whitespace) is skipped in the sort key.
  ///
  /// Note: `ي`/`ى` and `ة`/`ه` unification is intentionally NOT applied here
  /// (unlike search normalization) so distinct Arabic spellings retain stable
  /// alphabetical separation.
  static String compute(
    String? input, {
    bool ignoreLeadingArticles = true,
    SortScriptOrder scriptOrder = SortScriptOrder.latinFirst,
  }) {
    if (input == null || input.isEmpty) return '';

    final rawTrimmed =
        TextNormalizer.stripDiacriticsAndTatweel(input).trimLeft();
    if (rawTrimmed.isEmpty) return '';

    var normalized = TextNormalizer.normalizeForSort(input);
    if (normalized.isEmpty) return '';

    if (ignoreLeadingArticles) {
      normalized = _stripLeadingArticle(
        normalized: normalized,
        rawTrimmedNoDiacritics: rawTrimmed,
      );
    }

    final natural = _encodeNaturalNumbers(normalized);
    if (scriptOrder == SortScriptOrder.latinFirst) {
      // ASCII digits (0x30..0x39) < Latin (0x61..0x7A) < Arabic (0x0600..0x08FF).
      return natural;
    }

    return _applyArabicFirstOrder(natural);
  }

  /// Compares [a] and [b] using [compute], breaking normalized ties by raw text.
  static int compare(
    String? a,
    String? b, {
    bool ignoreLeadingArticles = true,
    SortScriptOrder scriptOrder = SortScriptOrder.latinFirst,
  }) {
    final keyA = compute(
      a,
      ignoreLeadingArticles: ignoreLeadingArticles,
      scriptOrder: scriptOrder,
    );
    final keyB = compute(
      b,
      ignoreLeadingArticles: ignoreLeadingArticles,
      scriptOrder: scriptOrder,
    );
    final keyCmp = keyA.compareTo(keyB);
    if (keyCmp != 0) return keyCmp;

    final normA = TextNormalizer.normalizeForSort(a);
    final normB = TextNormalizer.normalizeForSort(b);
    final normCmp = normA.compareTo(normB);
    if (normCmp != 0) return normCmp;

    return (a ?? '').compareTo(b ?? '');
  }

  static String _stripLeadingArticle({
    required String normalized,
    required String rawTrimmedNoDiacritics,
  }) {
    final enMatch = _leadingEnglishArticle.firstMatch(normalized);
    if (enMatch != null) {
      return normalized.substring(enMatch.end);
    }

    // Only strip Arabic definite article "ال" when the original text (after
    // tashkeel/tatweel removal) begins with bare Alef ('ا' or 'ٱ') + 'ل'
    // followed by a non-whitespace letter (e.g. "القمر" -> "قمر", "الأمل" ->
    // "امل"), avoiding false stripping on Hamza words like "ألبوم" or "ألوان".
    if (rawTrimmedNoDiacritics.length >= 3 &&
        (rawTrimmedNoDiacritics.codeUnitAt(0) == 0x0627 ||
            rawTrimmedNoDiacritics.codeUnitAt(0) == 0x0671) &&
        rawTrimmedNoDiacritics.codeUnitAt(1) == 0x0644 &&
        rawTrimmedNoDiacritics.codeUnitAt(2) != 0x0020 &&
        normalized.length >= 3 &&
        normalized.startsWith('ال')) {
      return normalized.substring(2);
    }

    return normalized;
  }

  /// Encodes contiguous ASCII digit runs as `0<2-digit-length><trimmed-digits>`
  /// so natural numeric ordering (`2` < `10` < `100`) works under plain string
  /// comparison in both Dart and SQLite `ORDER BY`.
  static String _encodeNaturalNumbers(String input) {
    final out = StringBuffer();
    var i = 0;
    final len = input.length;
    while (i < len) {
      final code = input.codeUnitAt(i);
      if (code >= 0x0030 && code <= 0x0039) {
        final start = i;
        while (i < len) {
          final c = input.codeUnitAt(i);
          if (c < 0x0030 || c > 0x0039) break;
          i++;
        }
        var digits = input.substring(start, i);
        // Strip leading zeros so "02" and "2" share numeric magnitude.
        var firstNonZero = 0;
        while (firstNonZero < digits.length - 1 &&
            digits.codeUnitAt(firstNonZero) == 0x0030) {
          firstNonZero++;
        }
        digits = digits.substring(firstNonZero);
        final lengthTag = digits.length.clamp(1, 99).toString().padLeft(2, '0');
        out.write('0');
        out.write(lengthTag);
        out.write(digits);
      } else {
        out.writeCharCode(code);
        i++;
      }
    }
    return out.toString();
  }

  /// Shifts non-Arabic letters (`0x0041..0x05FF`) into the BMP Private Use Area
  /// (`0xE041..0xE5FF`) so digits (`0x30..0x39`) < Arabic (`0x0600..0x08FF`) <
  /// Latin/other LTR scripts under plain UTF-16 code-unit comparison.
  static String _applyArabicFirstOrder(String input) {
    final out = StringBuffer();
    for (var i = 0; i < input.length; i++) {
      final code = input.codeUnitAt(i);
      if ((code >= 0x0041 && code <= 0x005A) ||
          (code >= 0x0061 && code <= 0x007A) ||
          (code >= 0x00C0 && code <= 0x058F)) {
        out.writeCharCode(0xE000 + code);
      } else {
        out.writeCharCode(code);
      }
    }
    return out.toString();
  }
}

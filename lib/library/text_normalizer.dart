/// Pure Dart text normalization utility for search, identity keys, and sorting.
///
/// Strips Arabic diacritics (harakat/tashkeel) and tatweel, unifies Arabic
/// Alef variants, normalizes Arabic-Indic and Persian digits to ASCII digits,
/// strips common Latin accents, and lowers case.
///
/// Search normalization (`normalize` / `normalizeForSearch`) additionally unifies
/// `ى -> ي` and `ة -> ه` (and makes leading `ال` optional in `normalizeForSearch`)
/// to maximize search recall. Sort normalization (`normalizeForSort`) preserves
/// `ى`/`ي` and `ة`/`ه` as distinct letters so alphabetical sorting does not
/// collapse distinct Arabic spellings.
library;

/// Text normalization helper for indexing, sorting, and search query pre-processing.
abstract final class TextNormalizer {
  static final RegExp _arabicTashkeel = RegExp(
    r'[\u064B-\u065F\u0670\u0640]',
  );

  static final RegExp _arabicAlefVariants = RegExp(r'[آأإٱ]');

  static final RegExp _arabicIndicAndPersianDigits = RegExp(
    r'[\u0660-\u0669\u06F0-\u06F9]',
  );

  static final RegExp _accentRegex = RegExp(
    r'[àáâãäåāèéêëēìíîïīòóôõöøōùúûüūýÿçćčñńšžßæœ]',
  );

  static const Map<String, String> _accentMap = {
    'à': 'a', 'á': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', 'ā': 'a',
    'è': 'e', 'é': 'e', 'ê': 'e', 'ë': 'e', 'ē': 'e',
    'ì': 'i', 'í': 'i', 'î': 'i', 'ï': 'i', 'ī': 'i',
    'ò': 'o', 'ó': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', 'ø': 'o', 'ō': 'o',
    'ù': 'u', 'ú': 'u', 'û': 'u', 'ü': 'u', 'ū': 'u',
    'ý': 'y', 'ÿ': 'y',
    'ç': 'c', 'ć': 'c', 'č': 'c',
    'ñ': 'n', 'ń': 'n',
    'š': 's',
    'ž': 'z',
    'ß': 'ss',
    'æ': 'ae',
    'œ': 'oe',
  };

  /// Converts Arabic-Indic (`\u0660-\u0669`) and Persian (`\u06F0-\u06F9`)
  /// digits in [input] to Western ASCII digits (`0`-`9`).
  static String normalizeDigits(String input) {
    if (input.isEmpty) return input;
    return input.replaceAllMapped(_arabicIndicAndPersianDigits, (m) {
      final code = m.group(0)!.codeUnitAt(0);
      if (code >= 0x0660 && code <= 0x0669) {
        return String.fromCharCode(0x0030 + (code - 0x0660));
      }
      return String.fromCharCode(0x0030 + (code - 0x06F0));
    });
  }

  static String _normalizeBase(
    String? input, {
    required bool unifyYaaAndTaaMarbuta,
  }) {
    if (input == null || input.isEmpty) return '';

    var hasNonAscii = false;
    for (var i = 0; i < input.length; i++) {
      if (input.codeUnitAt(i) > 127) {
        hasNonAscii = true;
        break;
      }
    }

    var result = input.toLowerCase();

    if (hasNonAscii) {
      // 1. Remove Arabic harakat/tashkeel & tatweel.
      result = result.replaceAll(_arabicTashkeel, '');

      // 2. Unify Arabic-Indic and Persian digits to ASCII 0-9.
      result = normalizeDigits(result);

      // 3. Unify Arabic Alef variants (and optionally ى/ي and ة/ه).
      result = result.replaceAll(_arabicAlefVariants, 'ا');
      if (unifyYaaAndTaaMarbuta) {
        result = result.replaceAll('ى', 'ي').replaceAll('ة', 'ه');
      }

      // 4. Normalize Latin accented letters in a single pass.
      result = result.replaceAllMapped(_accentRegex, (m) {
        return _accentMap[m.group(0)!] ?? m.group(0)!;
      });
    }

    // 5. Collapse consecutive whitespace and trim.
    return result.contains(RegExp(r'\s{2,}')) ||
            result.contains('\t') ||
            result.contains('\n') ||
            result.contains('\r')
        ? result.replaceAll(RegExp(r'\s+'), ' ').trim()
        : result.trim();
  }

  /// Normalizes [input] for canonical identity keys and base search matching.
  ///
  /// Converts to lowercase, strips Arabic diacritics/tatweel, converts
  /// Arabic-Indic/Persian digits to ASCII digits, unifies Alef variants plus
  /// `ى -> ي` and `ة -> ه`, strips Latin accents, and condenses whitespace.
  static String normalize(String? input) {
    return _normalizeBase(input, unifyYaaAndTaaMarbuta: true);
  }

  /// Normalizes [input] for sorting without collapsing `ى`/`ي` or `ة`/`ه`.
  ///
  /// Why: in Arabic collation, `ي` vs `ى` and `ة` vs `ه` are distinct letters
  /// and should keep their alphabetical distinction when sorting, whereas
  /// search unifies them for keyboard/spelling tolerance.
  static String normalizeForSort(String? input) {
    return _normalizeBase(input, unifyYaaAndTaaMarbuta: false);
  }

  /// Normalizes [input] symmetrically for search queries and targets.
  ///
  /// Applies [normalize] (tashkeel/tatweel strip, Alef/`ى`/`ة` unification,
  /// Arabic-Indic & Persian digits -> ASCII, Latin accents, lowercasing) and
  /// strips a leading `"ال"` from tokens of length >= 4 so `"قمر"` matches
  /// `"القمر"` and vice versa.
  static String normalizeForSearch(String? input) {
    final base = normalize(input);
    if (base.isEmpty) return '';

    final tokens = base.split(' ');
    var changed = false;
    for (var i = 0; i < tokens.length; i++) {
      final token = tokens[i];
      if (token.length >= 4 && token.startsWith('ال')) {
        tokens[i] = token.substring(2);
        changed = true;
      }
    }
    return changed ? tokens.join(' ') : base;
  }

  /// Strips Arabic tashkeel and tatweel without Alef or letter unification.
  ///
  /// Useful when inspecting original bare-Alef prefixes such as `"ال"`.
  static String stripDiacriticsAndTatweel(String input) {
    if (input.isEmpty) return input;
    return input.replaceAll(_arabicTashkeel, '');
  }
}

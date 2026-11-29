import 'package:flutter/widgets.dart';

/// Detects text direction by scanning [text] for the first strong directional
/// character.
///
/// Neutral characters (whitespace, ASCII punctuation/digits, Arabic-Indic and
/// Persian digits, Arabic diacritics, and directional formatting marks) are
/// skipped. Returns [TextDirection.rtl] for Arabic/Hebrew/Syriac/Thaana scripts
/// and [TextDirection.ltr] otherwise (including empty or neutral-only strings).
TextDirection detectTextDirection(String text) {
  if (text.isEmpty) {
    return TextDirection.ltr;
  }

  for (final rune in text.runes) {
    // Skip ASCII control codes, spaces, common punctuation, and ASCII digits.
    if (rune <= 0x0040) continue;
    // Skip ASCII brackets, symbols, and Latin-1 punctuation/symbols.
    if (rune >= 0x005B && rune <= 0x0060) continue;
    if (rune >= 0x007B && rune <= 0x00BF) continue;
    // Skip general punctuation, directional marks/isolates, currency, symbols.
    if (rune >= 0x2000 && rune <= 0x2BFF) continue;
    // Skip Arabic Letter Mark, Arabic honorifics, and tashkeel/harakat.
    if (rune >= 0x0610 && rune <= 0x061C) continue;
    if (rune >= 0x064B && rune <= 0x065F) continue;
    if (rune == 0x0670) continue;
    // Skip Arabic-Indic digits & punctuation and Persian digits.
    if (rune >= 0x0660 && rune <= 0x066C) continue;
    if (rune >= 0x06F0 && rune <= 0x06F9) continue;

    // Strong RTL ranges: Hebrew, Arabic, Syriac, Thaana, NKo, Arabic Extended,
    // and Arabic Presentation Forms.
    if ((rune >= 0x0590 && rune <= 0x05FF) ||
        (rune >= 0x0600 && rune <= 0x08FF) ||
        (rune >= 0xFB50 && rune <= 0xFDFF) ||
        (rune >= 0xFE70 && rune <= 0xFEFF)) {
      return TextDirection.rtl;
    }

    // Strong LTR script (Latin, Greek, Cyrillic, CJK, etc.).
    return TextDirection.ltr;
  }

  return TextDirection.ltr;
}

/// Renders [text] with independent per-string [TextDirection] resolved via
/// [detectTextDirection] and [TextAlign.start] by default.
class BidiText extends StatelessWidget {
  /// Displayed string.
  final String text;

  /// Optional text style.
  final TextStyle? style;

  /// Maximum number of lines.
  final int? maxLines;

  /// Visual overflow behavior.
  final TextOverflow? overflow;

  /// Whether the text should break at soft line breaks.
  final bool? softWrap;

  /// Text alignment, defaulting to [TextAlign.start] so each line aligns to
  /// its own detected directional edge.
  final TextAlign textAlign;

  /// Creates a [BidiText].
  const BidiText(
    this.text, {
    super.key,
    this.style,
    this.maxLines,
    this.overflow,
    this.softWrap,
    this.textAlign = TextAlign.start,
  });

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: style,
      maxLines: maxLines,
      overflow: overflow,
      softWrap: softWrap,
      textAlign: textAlign,
      textDirection: detectTextDirection(text),
    );
  }
}

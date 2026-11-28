/// The brand word always written by the pen (Latin, LTR).
const String kIntroHeroText = 'Aestheticy';

/// English text whose pen advance is the width budget of the welcome line when
/// the localized welcome text cannot be drawn with the pen font.
const String kIntroWelcomeBudgetText = 'Welcome to';

/// Longest user name (in user-perceived characters) shown by the intro.
const int kIntroMaxUserChars = 24;

/// Whether [rune] extends the previous character instead of starting a new one
/// (combining marks, variation selectors, joiners, emoji skin tones).
bool _extendsPrevious(int rune) {
  return (rune >= 0x0300 && rune <= 0x036F) ||
      (rune >= 0x0483 && rune <= 0x0489) ||
      (rune >= 0x0591 && rune <= 0x05BD) ||
      (rune >= 0x064B && rune <= 0x065F) ||
      rune == 0x0670 ||
      (rune >= 0x06D6 && rune <= 0x06DC) ||
      (rune >= 0x1AB0 && rune <= 0x1AFF) ||
      (rune >= 0x1DC0 && rune <= 0x1DFF) ||
      rune == 0x200C ||
      rune == 0x200D ||
      (rune >= 0x20D0 && rune <= 0x20FF) ||
      (rune >= 0xFE00 && rune <= 0xFE0F) ||
      (rune >= 0xFE20 && rune <= 0xFE2F) ||
      (rune >= 0x1F3FB && rune <= 0x1F3FF);
}

/// Splits [text] into user-perceived characters (base rune plus its combining
/// marks and joined sequences); a pragmatic, dependency-free approximation.
List<String> introCharacters(String text) {
  final clusters = <StringBuffer>[];
  var joinNext = false;
  for (final rune in text.runes) {
    if (clusters.isNotEmpty && (joinNext || _extendsPrevious(rune))) {
      clusters.last.writeCharCode(rune);
    } else {
      clusters.add(StringBuffer()..writeCharCode(rune));
    }
    joinNext = rune == 0x200D;
  }
  return [for (final c in clusters) c.toString()];
}

/// Resolves the third line: the trimmed, control-character-free [userName]
/// limited to [kIntroMaxUserChars] characters, or [credit] when empty.
String resolveIntroUserLine({
  required String userName,
  required String credit,
}) {
  final cleaned = userName
      .replaceAll(RegExp(r'[\u0000-\u001F\u007F\u2028\u2029]+'), ' ')
      .trim();
  if (cleaned.isEmpty) return credit;
  final limited =
      introCharacters(cleaned).take(kIntroMaxUserChars).join().trim();
  return limited.isEmpty ? credit : limited;
}

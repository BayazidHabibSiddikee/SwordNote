/// Translate only the ten Bengali decimal digit code points (U+09E6–U+09EF).
/// This is a calculation/search copy, not OCR correction, transliteration,
/// whitespace cleanup or Unicode compatibility normalization. In particular
/// signs, punctuation, fractions and superscript/subscript digits survive.
String normalizeBanglaNumerals(String input) => input.replaceAllMapped(
  RegExp(r'[\u09E6-\u09EF]'),
  (match) => String.fromCharCode(0x30 + match[0]!.codeUnitAt(0) - 0x09E6),
);

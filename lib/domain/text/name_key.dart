/// Two names with the same key are the same name for the user. To compare names
/// only, never to show or to save.
///
/// Capitals are ignored, and so is the way an accent is stored: "é" is one
/// character when typed on the phone, but often two ("e", then the accent
/// alone) in the names of the files of a Mac or in a text copied from a PDF.
/// Both look the same.
///
/// Dart cannot do it without a package. Covered: the letters with one accent of
/// the French and of the other European languages (Unicode U+00C0 to U+017F).
/// Any other character is kept as it is. Names that really differ keep
/// different keys: "e" and "é", "o" and "ø", "oe" and "œ".
String nameKey(String name) => name.toLowerCase().replaceAllMapped(
  _letterThenAccent,
  (match) => _composed[match[0]] ?? match[0]!,
);

final _letterThenAccent = RegExp('[a-z][\u0300-\u036f]');

/// "e" followed by the accent alone gives "é".
final _composed = {
  for (final MapEntry(key: accent, value: pairs) in _pairs.entries)
    for (final pair in pairs.split(' ')) '${pair[0]}$accent': pair[1],
};

/// By accent: each letter without it, then with it.
const _pairs = {
  '\u0300': 'aà eè iì oò uù', // grave
  '\u0301': 'aá eé ií oó uú yý cć lĺ nń rŕ sś zź', // acute
  '\u0302': 'aâ eê iî oô uû cĉ gĝ hĥ jĵ sŝ wŵ yŷ', // circumflex
  '\u0303': 'aã nñ oõ iĩ uũ', // tilde
  '\u0304': 'aā eē iī oō uū', // macron
  '\u0306': 'aă eĕ gğ iĭ oŏ uŭ', // breve
  '\u0307': 'cċ eė gġ zż', // dot above
  '\u0308': 'aä eë iï oö uü yÿ', // diaeresis
  '\u030a': 'aå uů', // ring
  '\u030b': 'oő uű', // double acute
  '\u030c': 'cč dď eě lľ nň rř sš tť zž', // caron
  '\u0327': 'cç gģ kķ lļ nņ rŗ sş tţ', // cedilla
  '\u0328': 'aą eę iį uų', // ogonek
};

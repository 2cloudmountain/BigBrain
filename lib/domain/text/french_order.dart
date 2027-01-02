import 'name_key.dart';

/// Compares two texts the way a French reader sorts them. Used with
/// List.sort: negative if [a] comes first, positive if [b] does, 0 if equal.
///
/// SQLite compares the codes of the letters, which puts "Électronique" and
/// "analyse" after "Topologie", and "Chapitre 10" before "Chapitre 2". Here:
/// - capitals and accents are ignored;
/// - a group of digits is compared as a number.
int compareFrench(String a, String b) => _compareKeys(_keyOf(a), _keyOf(b));

/// [items] in the order of [compareFrench] for their [textOf]; those with the
/// same text keep their order. Faster than List.sort on a long list: each text
/// is prepared once.
List<T> sortedFrench<T>(Iterable<T> items, String Function(T item) textOf) {
  final keyed = [
    for (final (index, item) in items.indexed)
      (key: _keyOf(textOf(item)), index: index, item: item),
  ];
  keyed.sort((a, b) {
    final byText = _compareKeys(a.key, b.key);
    return byText != 0 ? byText : a.index - b.index;
  });
  return [for (final entry in keyed) entry.item];
}

typedef _Key = ({String text, List<String> parts});

_Key _keyOf(String text) => (text: text, parts: _split(text));

int _compareKeys(_Key a, _Key b) {
  final partsA = a.parts;
  final partsB = b.parts;
  for (var i = 0; i < partsA.length && i < partsB.length; i++) {
    final result = _comparePart(partsA[i], partsB[i]);
    if (result != 0) return result;
  }
  final byLength = partsA.length.compareTo(partsB.length);
  if (byLength != 0) return byLength;
  // "Cote" and "Côté": same letters, so compare the original texts to always
  // get the same order.
  return a.text.compareTo(b.text);
}

/// Either a group of digits or a group of anything else.
final _part = RegExp(r'\d+|\D+');

/// "Chapitre 10" gives ["chapitre ", "10"].
List<String> _split(String text) {
  return [
    for (final match in _part.allMatches(simplifyFrench(text))) match[0]!,
  ];
}

int _comparePart(String a, String b) {
  // BigInt and not int: a title may contain more digits than an int can hold.
  final numberA = BigInt.tryParse(a);
  final numberB = BigInt.tryParse(b);
  if (numberA != null && numberB != null) return numberA.compareTo(numberB);
  return a.compareTo(b);
}

/// Lower case, without accents. To compare texts, never to show them.
String simplifyFrench(String text) {
  return nameKey(text)
      .split('')
      .map((letter) => _withoutAccent[letter] ?? letter)
      .join();
}

const _withoutAccent = {
  'à': 'a',
  'â': 'a',
  'ä': 'a',
  'æ': 'ae',
  'ç': 'c',
  'é': 'e',
  'è': 'e',
  'ê': 'e',
  'ë': 'e',
  'î': 'i',
  'ï': 'i',
  'ô': 'o',
  'ö': 'o',
  'œ': 'oe',
  'ù': 'u',
  'û': 'u',
  'ü': 'u',
  'ÿ': 'y',
};

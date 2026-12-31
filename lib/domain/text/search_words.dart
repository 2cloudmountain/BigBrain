/// The words of [text], in order, to compare them in a search: in lower case,
/// without accents, and without the marks of Markdown and LaTeX.
///
/// "sous-groupe" gives two words. A LaTeX command is a word ("\ker" gives
/// "ker"), except those that only change the look of what follows:
/// "$\mathbb{Z}/n\mathbb{Z}$" gives "z" and "nz", as "Z/nZ".
List<String> searchWords(String text) {
  final words = <String>[];
  final word = StringBuffer();
  void endWord() {
    if (word.isEmpty) return;
    words.add('$word');
    word.clear();
  }

  // One element per open brace: true if it belongs to a command that only
  // changes the look, so that it does not cut the word.
  final braces = <bool>[];
  final units = text.codeUnits;
  for (var i = 0; i < units.length; i++) {
    final unit = units[i];
    if (unit == _backslash) {
      final start = i + 1;
      var end = start;
      while (end < units.length && _isAsciiLetter(units[end])) {
        end++;
      }
      if (end == start) {
        // "\$" or "\_".
        endWord();
        continue;
      }
      final command = text.substring(start, end);
      i = end - 1;
      if (_lookCommands.contains(command)) {
        while (i + 1 < units.length && units[i + 1] == _space) {
          i++;
        }
        if (i + 1 < units.length && units[i + 1] == _openBrace) {
          i++;
          braces.add(true);
        }
      } else {
        endWord();
        words.add(_commandWords[command] ?? command.toLowerCase());
      }
    } else if (unit == _openBrace) {
      braces.add(false);
      endWord();
    } else if (unit == _closeBrace) {
      if (braces.isEmpty || !braces.removeLast()) endWord();
    } else if (_isAsciiLetter(unit)) {
      word.writeCharCode(unit | 0x20);
    } else if (unit >= 0x30 && unit <= 0x39) {
      word.writeCharCode(unit);
    } else if (unit < 0xC0) {
      endWord();
    } else if (unit >= 0x300 && unit <= 0x36F) {
      // An accent alone: it follows its letter.
    } else if (unit < 0x180) {
      final letter = _plainLetters[unit - 0xC0];
      letter == ' ' ? endWord() : word.write(_ligatures[letter] ?? letter);
    } else if (unit < 0x2000) {
      // Greek and other alphabets.
      word.write(String.fromCharCode(unit).toLowerCase());
    } else {
      endWord();
    }
  }
  endWord();
  return words;
}

bool _isAsciiLetter(int unit) =>
    (unit >= 0x41 && unit <= 0x5A) || (unit >= 0x61 && unit <= 0x7A);

const _backslash = 0x5C;
const _space = 0x20;
const _openBrace = 0x7B;
const _closeBrace = 0x7D;

const _lookCommands = {
  'mathbb', 'mathrm', 'mathcal', 'mathbf', 'mathsf', 'mathfrak', 'mathscr', //
  'mathit', 'boldsymbol', 'operatorname', 'text', 'textbf', 'textit', 'mbox',
  'overline', 'widehat', 'widetilde', 'hat', 'tilde', 'bar', 'vec',
};

/// The variants of a Greek letter are the same word.
const _commandWords = {
  'varepsilon': 'epsilon',
  'varphi': 'phi',
  'vartheta': 'theta',
  'varrho': 'rho',
};

/// The letters of Unicode U+00C0 to U+017F without their accent. A space: not
/// a letter. A capital: see [_ligatures].
const _plainLetters =
    'aaaaaaAceeeeiiiidnooooo ouuuuytSaaaaaaAceeeeiiiidnooooo ouuuuyty'
    'aaaaaaccccccccddddeeeeeeeeeegggggggghhhhiiiiiiiiiiIIjjkkklllllll'
    'lllnnnnnnnnnooooooOOrrrrrrssssssssttttttuuuuuuuuuuuuwwyyyzzzzzzs';

const _ligatures = {'A': 'ae', 'S': 'ss', 'O': 'oe', 'I': 'ij'};

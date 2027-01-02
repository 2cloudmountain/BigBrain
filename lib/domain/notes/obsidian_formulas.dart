/// What each environment of Obsidian becomes. The app does not know those on
/// the left; both know those on the right, which look the same.
const _environments = {
  'align': 'aligned',
  'align*': 'aligned',
  'split': 'aligned',
  'alignat': 'alignedat',
  'alignat*': 'alignedat',
  'gather': 'array',
  'gather*': 'array',
  'gathered': 'array',
};

/// Only numbers a formula: its content is enough.
const _equations = {'equation', 'equation*'};

final _isConcerned = RegExp(
  r'\\tag(?![a-zA-Z])'
  r'|\\begin\s*\{(?:align(?:at)?\*?|split|gather(?:ed|\*)?|equation\*?)\}',
);

/// The parts of a formula that matter here. In order: the start or the end of
/// an environment (groups 1 and 2), a comment, a number written by hand (group
/// 3: a * for no parentheses; group 4: its text, without any command), the end
/// of a row (group 5: the space under it), another command, another sign.
final _part = RegExp(
  r'\\(begin|end)\s*\{([a-zA-Z]+\*?)\}'
  r'|%[^\n]*'
  r'|\\tag(\*?)\s*\{([^{}\\$%#&_^~]*)\}'
  r'|\\\\\*?(\[\s*-?[\d.]+\s*[a-z]+\s*\])?'
  r'|\\[a-zA-Z]+|\\[^]'
  r'|\s+|[^]',
);

/// The ">" of a quote, at the start of the next lines of a formula.
final _quoteSigns = RegExp(r'(?:[ \t]*>)+');

final _option = RegExp(r'\s*\[');

final _letter = RegExp('[a-zA-Z]');

final _number = RegExp(r'^[\d.]+$');

/// An environment that is open, or the formula itself (without a name).
class _Environment {
  _Environment(this.name, {required this.depth});

  final String name;

  /// How many { are open around it.
  final int depth;

  bool isFirstRow = true;

  /// The number of & in the current row.
  int columns = 0;

  /// The place of the last thing of the current row, except spaces.
  int? lastPlace;

  /// The numbers of the current row, and the place of each one.
  final tags = <({int place, String text})>[];

  bool get isEquation => _equations.contains(name);
  bool get isGathered => _environments[name] == 'array';
  bool get isAligned => _environments[name] == 'aligned';

  /// True if it writes a number for each row.
  bool get hasNumbers => isEquation || _environments.containsKey(name);
}

/// Rewrites what Obsidian can show in a formula and the app cannot: align,
/// gather, split, equation and \tag.
///
/// [tex] is the formula without its $. It is returned as it is if it is not
/// complete, or if the result could mean something else: the app then shows its
/// code. If [isQuoted], its lines start with the ">" of a quote.
String adaptFormula(String tex, {bool isQuoted = false}) =>
    _isConcerned.hasMatch(tex) ? _rewrite(tex, isQuoted) ?? tex : tex;

/// Same as [adaptFormula], but null if the formula must be left as it is.
String? _rewrite(String tex, bool isQuoted) {
  final out = <String>[];
  final open = [_Environment('', depth: 0)];
  var depth = 0;
  // An equation is only removed if it is the whole formula.
  var isAfterEquation = false;
  // Nothing can be added at the end of a comment.
  var isInComment = false;

  /// Writes the numbers of a row at its end: that is where they are shown.
  void endRow(_Environment environment) {
    for (final (:place, :text) in environment.tags) {
      if (place > (environment.lastPlace ?? -1)) {
        out[place] = text;
      } else {
        out.add(text);
      }
    }
    environment
      ..tags.clear()
      ..isFirstRow = false
      ..columns = 0
      ..lastPlace = null;
  }

  for (var i = 0; i < tex.length;) {
    final match = _part.matchAsPrefix(tex, i)!;
    final part = match[0]!;
    i = match.end;
    final here = open.last;
    final isInRow = depth == here.depth;

    // Spaces and comments.
    if (part.trim().isEmpty || part.startsWith('%')) {
      out.add(part);
      isInComment = part.startsWith('%');
      if (isQuoted && part.contains('\n')) {
        final signs = _quoteSigns.matchAsPrefix(tex, i);
        if (signs != null) {
          out.add(signs[0]!);
          i = signs.end;
        }
      }
      continue;
    }
    if (isAfterEquation) return null;

    if (match[4] case final tag?) {
      if (!isInRow) return null;
      final text = match[3]!.isEmpty ? '($tag)' : tag;
      here.tags.add((
        place: out.length,
        text: '\\qquad ${_number.hasMatch(tag) ? text : '\\text{$text}'}',
      ));
      // Written later. Meanwhile, "\pi\tag{1}x" must not become "\pix".
      out.add(_letter.matchAsPrefix(tex, i) != null ? ' ' : '');
      continue;
    }
    if (part == r'\tag' || part == r'\verb') return null;
    if ((part == r'\notag' || part == r'\nonumber') && here.hasNumbers) {
      continue;
    }

    if (match[1] == 'end') {
      if (open.length == 1 || here.name != match[2] || !isInRow) return null;
      final isEmpty = here.lastPlace == null;
      endRow(here);
      open.removeLast();
      if (here.isEquation) {
        if (isEmpty) return null;
        isAfterEquation = true;
        continue;
      }
      out.add('\\end{${_environments[here.name] ?? here.name}}');
      open.last.lastPlace = out.length - 1;
      continue;
    }

    if (isInRow && (part.startsWith(r'\\') || part == r'\cr')) {
      if (here.isEquation) return null;
      endRow(here);
      // "\\*" does not cut the page there. The app would show the *.
      out.add(
        part.startsWith(r'\\*') && here.hasNumbers
            ? part.replaceFirst('*', '')
            : part,
      );
      continue;
    }

    if (isInRow && here.lastPlace == null) {
      // A row of gather is drawn in full size, one of array is not.
      if (here.isGathered) out.add(r'\displaystyle ');
      // Otherwise "aligned" would take "[0,1]" for an option.
      if (here.isAligned && here.isFirstRow && part == '[') out.add('{}');
    }

    if (match[1] == 'begin') {
      final environment = _Environment(match[2]!, depth: depth);
      if (environment.isEquation) {
        if (open.length > 1 || here.lastPlace != null || here.tags.isNotEmpty) {
          return null;
        }
      } else {
        out.add(switch (_environments[environment.name]) {
          null => part,
          'array' => r'\begin{array}{c}',
          final name => '\\begin{$name}',
        });
        here.lastPlace = out.length - 1;
      }
      // An option: "[t]".
      if (environment.name == 'gathered' &&
          _option.matchAsPrefix(tex, i) != null) {
        return null;
      }
      open.add(environment);
      continue;
    }

    if (part == '{') depth++;
    if (part == '}' && --depth < here.depth) return null;
    if (part == '&' && isInRow) {
      if (here.isGathered) return null;
      here.columns++;
      // align leaves a space between its equations, aligned does not.
      if ((here.name == 'align' || here.name == 'align*') &&
          here.columns.isEven) {
        out.add(r'\qquad ');
      }
    }
    out.add(part);
    here.lastPlace = out.length - 1;
  }

  if (open.length > 1 || depth > 0) return null;
  final length = out.length;
  endRow(open.single);
  return isInComment && out.length > length ? null : out.join();
}

/// What a part hidden by [NoteMasker] is.
enum MaskKind { code, codeBlock, math, mathBlock, escape }

typedef _Mask = ({String text, MaskKind kind});

/// Hides the code and the formulas of a note, so that the rest can be changed
/// without any risk for them.
///
/// Each one becomes a mark: a short text that no note contains. [unmask] puts
/// the original text back. The comments (%%...%%) are removed on the way,
/// because only this reading knows that a %% inside a code is not a comment.
///
/// A course of the app ([isCourse]) is not read like a note: %% is only a text
/// there, and "$ x $" is a formula. They are written as Obsidian needs them.
class NoteMasker {
  NoteMasker({this.isCourse = false});

  final bool isCourse;

  final _masks = <_Mask>[];

  // Unicode keeps these two characters for the private use of programs: they
  // never are in a text.
  static const _open = '\uFDD0';
  static const _close = '\uFDD1';

  /// Finds a mark. Group 1: its number.
  static final mark = RegExp('$_open(\\d+)$_close');

  /// Start of a line inside quotes: "> ", "> > "...
  static const _quotes = r'(?:[ \t]*>)*';

  /// First line of a code block, maybe in a quote or a list.
  /// Group 1: what comes before; group 2: the ``` or ~~~.
  static final _fence = RegExp(
    r'((?:[ \t]*>)*[ \t]*(?:(?:[-*+]|\d{1,9}[.)])[ \t]+)*)'
    r'(`{3,}(?=[^`\n]*(?:\n|$))|~{3,})',
  );

  /// A line of a code block made only of spaces at its start.
  static final _indentedCode = RegExp(r'(?: {4}|\t)[^\n]*\S[^\n]*');
  static final _heading = RegExp(r' {0,3}#{1,6}(?:[ \t]|$)');
  static final _rule = RegExp(
    r' {0,3}(?:(?:-[ \t]*){3,}|(?:\*[ \t]*){3,}|(?:_[ \t]*){3,})$',
  );
  static final _calloutLine = RegExp('$_quotes[ \\t]*>[ \\t]*\\[!');
  static final _listItem = RegExp(r'[ \t]*(?:[-*+]|\d{1,9}[.)])[ \t]');

  /// A line that ends a list even without a blank line before it.
  static final _endsList = RegExp(r'#{1,6}(?:[ \t]|$)|>|(?:[-*_][ \t]*){3,}$');

  static final _blankLine = RegExp('\\n$_quotes[ \\t]*(?=\\n)');
  static final _escape = RegExp(r'\\[!-/:-@\[-`{-~]');
  static final _backticks = RegExp('`+');

  /// A $$, or an escaped character, which is not the start of one.
  static final _displaySign = RegExp(r'\\[^]|\$\$');

  /// A formula as Obsidian reads it: no space just inside the $, no digit just
  /// after. So "5 $ et 10 $" is a text.
  static final _inlineMath = RegExp(
    r'\$(?![\s$])(?:\\.|[^\\$\n])*?(?<!\s)\$(?!\d)',
  );

  /// What the reader of the app takes for a formula (see MathInlineSyntax).
  static final _readerMath = RegExp(r'\$(?:\\.|[^\\$\n])+\$');

  /// What comes before the $ of a price: "5 $" or "5$".
  static final _amount = RegExp(r'\d[ \u00A0\u202F]?$');

  /// What follows the second $ if it opens a formula: "5 $ et $x$".
  static final _formulaStart = RegExp(r'[\p{L}\\]', unicode: true);

  /// "<https://...>".
  static final _autolink = RegExp(r'<[a-zA-Z][a-zA-Z0-9+.-]{1,31}:[^\s<>]*>');

  /// Replaces the code and the formulas of [text] by marks, and removes the
  /// comments.
  String mask(String text) {
    text = text.replaceAll(RegExp('[$_open$_close]'), '\uFFFD');
    _paragraph = (start: 0, end: -1);
    _signs = const [];
    _signIndex = const {};
    final out = StringBuffer();
    var i = 0;
    var isInList = false;
    var isAfterBlank = true;
    // False inside a paragraph: its next lines can have spaces at the start.
    var canStartCode = true;
    var isInCallout = false;
    // The second $ of a formula that Obsidian shows as a text.
    var plainDollar = -1;

    void hide(int end, MaskKind kind, [String? shown]) {
      out.write(_hide(shown ?? text.substring(i, end), kind));
      i = end;
    }

    while (i < text.length) {
      if (i == 0 || text[i - 1] == '\n') {
        final fence = _fence.matchAsPrefix(text, i);
        if (fence != null) {
          out.write(fence[1]);
          i += fence[1]!.length;
          canStartCode = false;
          isAfterBlank = false;
          isInList =
              _listItem.matchAsPrefix(fence[1]!) != null ||
              isInList && fence[1]!.startsWith(RegExp(r'[ \t]'));
          hide(_endOfFence(text, i, fence), MaskKind.codeBlock);
          continue;
        }
        final line = _lineAt(text, i);
        if (!line.trimLeft().startsWith('>')) {
          // The app ends a callout here, even without an empty line.
          if (isInCallout && isCourse) canStartCode = true;
          isInCallout = false;
        } else if (_calloutLine.matchAsPrefix(line) != null) {
          isInCallout = true;
        }
        // Four spaces are a code, except in a list, where they are a sub-list.
        if (canStartCode && !isInList) {
          final code = _indentedCode.matchAsPrefix(text, i);
          if (code != null) {
            isAfterBlank = false;
            hide(code.end, MaskKind.codeBlock);
            // The next line can go on with this code.
            if (i < text.length) out.write(text[i++]);
            continue;
          }
        }
        final wasAfterBlank = isAfterBlank;
        final isBlank = line.trim().isEmpty;
        isAfterBlank = isBlank;
        // A heading or a line "---" is never continued by the next line.
        canStartCode =
            isBlank ||
            _heading.matchAsPrefix(line) != null ||
            _rule.matchAsPrefix(line) != null;
        if (_listItem.matchAsPrefix(line) != null) {
          isInList = true;
        } else if (!isBlank &&
            !line.startsWith(RegExp(r'[ \t]')) &&
            // Without a blank line, it goes on with the text of the element.
            (wasAfterBlank || _endsList.matchAsPrefix(line) != null)) {
          isInList = false;
        }
      }

      switch (text[i]) {
        case r'\':
          final escape = _escape.matchAsPrefix(text, i);
          // "\|" separates a link from its label in a table: left visible.
          if (escape != null && text[i + 1] != '|') {
            hide(escape.end, MaskKind.escape);
            continue;
          }
        case '`':
          final ticks = _backticks.matchAsPrefix(text, i)![0]!;
          final end = _endOfCode(text, i + ticks.length, ticks.length);
          if (end != null) {
            hide(end, MaskKind.code);
          } else {
            out.write(ticks);
            i += ticks.length;
          }
          continue;
        case r'$' when i == plainDollar:
          break;
        case r'$' when text.startsWith(r'$$', i):
          final end = _endOfDisplayMath(text, i);
          if (end != null) {
            final math = text.substring(i, end);
            final before = text.substring(text.lastIndexOf('\n', i) + 1, i);
            if (math.contains('\n') && before.trim().isEmpty) {
              // The text after the formula is a paragraph.
              canStartCode = _lineAt(text, end).trim().isEmpty;
            }
            // The reader stops a formula at the first blank line. LaTeX has
            // none in a formula, so nothing is lost.
            hide(
              end,
              math.contains('\n') ? MaskKind.mathBlock : MaskKind.math,
              math.replaceAll(_blankLine, ''),
            );
          } else {
            out.write(r'$$');
            i += 2;
          }
          continue;
        case r'$':
          final math = _inlineMath.matchAsPrefix(text, i);
          if (math != null) {
            hide(math.end, MaskKind.math);
            continue;
          }
          if (isCourse) {
            final shown = _readerMath.matchAsPrefix(text, i);
            if (shown == null) break;
            final inside = text.substring(i + 1, shown.end - 1);
            final tex = inside.trim();
            // Obsidian shows a price as it is.
            final isAfterAmount = _amount.hasMatch(
              text.substring(i < 2 ? 0 : i - 2, i),
            );
            if (isAfterAmount &&
                _formulaStart.matchAsPrefix(text, shown.end) != null) {
              break;
            }
            if (tex.isNotEmpty &&
                // "\ ": the space was a part of the formula.
                !tex.endsWith(r'\') &&
                !_isDigitAt(text, shown.end) &&
                !(isAfterAmount && _amount.hasMatch(inside))) {
              hide(shown.end, MaskKind.math, '\$$tex\$');
              continue;
            }
            plainDollar = shown.end - 1;
            break;
          }
          // A price, for example. The \ stops the reader of the app from
          // taking it for a formula; it is not shown.
          if (_readerMath.matchAsPrefix(text, i) != null) {
            hide(i + 1, MaskKind.escape, r'\$');
            continue;
          }
        case '<' when isCourse:
          final link = _autolink.matchAsPrefix(text, i);
          if (link != null) {
            // No \ in an address: %25 is the code of the %.
            hide(link.end, MaskKind.code, link[0]!.replaceAll('%%', '%25%25'));
            continue;
          }
        case '%' when isCourse && text.startsWith('%%', i):
          hide(i + 2, MaskKind.escape, r'\%\%');
          continue;
        case '%' when text.startsWith('%%', i):
          final end = text.indexOf('%%', i + 2);
          // Never closed: kept, rather than losing the rest of the note.
          if (end == -1) {
            out.write('%%');
            i += 2;
            continue;
          }
          final startsLine = i == 0 || text[i - 1] == '\n';
          i = end + 2;
          // A comment alone on its lines leaves no empty line, which would
          // cut a paragraph in two.
          if (startsLine) {
            final rest = RegExp(r'[ \t]*(?:\n|$)').matchAsPrefix(text, i);
            if (rest != null) i = rest.end;
          }
          continue;
      }
      out.write(text[i++]);
    }
    return out.toString();
  }

  /// Writes [signs] ("> ") at the start of the lines hidden in [line], except
  /// the first one.
  void quoteHiddenLines(String line, String signs) {
    for (final match in mark.allMatches(line)) {
      final (:text, :kind) = _maskOf(match);
      _masks[int.parse(match[1]!)] = (
        text: text.replaceAll(RegExp(r'\n(?:(?:[ \t]*>)+ ?)?'), '\n$signs'),
        kind: kind,
      );
    }
  }

  /// Puts the code and the formulas back.
  String unmask(String text) =>
      text.replaceAllMapped(mark, (match) => _maskOf(match).text);

  /// Same as [unmask], for a row of a table: a | inside a formula would be
  /// taken for the end of the cell. The reader removes the \ added here.
  String unmaskInTable(String row) => row.replaceAllMapped(mark, (match) {
    final mask = _maskOf(match);
    return mask.kind == MaskKind.math
        ? mask.text.replaceAllMapped(
            // The characters already after a \ are skipped.
            RegExp(r'\\[^]|\|'),
            (part) => part[0] == '|' ? r'\|' : part[0]!,
          )
        : mask.text;
  });

  /// The kind of the mark that makes the whole [line], or null.
  MaskKind? kindOfLine(String line) {
    final match = mark.matchAsPrefix(line.trim());
    return match != null && match.end == line.trim().length
        ? _maskOf(match).kind
        : null;
  }

  static bool _isDigitAt(String text, int index) =>
      index < text.length && text[index].startsWith(RegExp(r'\d'));

  _Mask _maskOf(Match match) => _masks[int.parse(match[1]!)];

  String _hide(String text, MaskKind kind) {
    _masks.add((text: text, kind: kind));
    return '$_open${_masks.length - 1}$_close';
  }

  static String _lineAt(String text, int start) {
    final end = text.indexOf('\n', start);
    return text.substring(start, end == -1 ? text.length : end);
  }

  /// End of the code block whose ``` are at [start]. A block never closed goes
  /// on to the end of its quote, or of the note.
  static int _endOfFence(String text, int start, Match fence) {
    final sign = fence[2]!;
    // Other ">" are a part of the code.
    final depth = '>'.allMatches(fence[1]!).length;
    final quoted = RegExp('^(?:[ \\t]*>){$depth}');
    final closing = RegExp(
      '${quoted.pattern}[ \\t]*${sign[0]}{${sign.length},}[ \\t]*\$',
    );
    var end = text.indexOf('\n', start);
    while (end != -1) {
      final line = _lineAt(text, end + 1);
      if (!quoted.hasMatch(line)) return end;
      final next = end + 1 + line.length;
      if (closing.hasMatch(line)) return next;
      if (next >= text.length) break;
      end = next;
    }
    return text.length;
  }

  /// End of an inline code opened by [count] backticks, or null if it is not
  /// closed in its paragraph.
  int? _endOfCode(String text, int start, int count) {
    final limit = _endOfParagraph(text, start);
    for (final ticks in _backticks.allMatches(text, start)) {
      if (ticks.start >= limit) return null;
      if (ticks[0]!.length == count) return ticks.end;
    }
    return null;
  }

  /// The last answer of [_endOfParagraph]. A note can be one long paragraph,
  /// for example a list: reading it again for each code would take minutes.
  var _paragraph = (start: 0, end: -1);

  int _endOfParagraph(String text, int start) {
    if (start < _paragraph.start || start > _paragraph.end) {
      // allMatches is lazy: it stops at the first one.
      final blank = _blankLine.allMatches(text, start).firstOrNull;
      _paragraph = (start: start, end: blank?.start ?? text.length);
    }
    return _paragraph.end;
  }

  /// The place of each $$ from one of them to the end of the text, except
  /// those of a code. Searched once, for the same reason.
  var _signs = const <int>[];

  /// The index in [_signs] of each place.
  var _signIndex = const <int, int>{};

  int _indexOfSign(String text, int start) {
    if (_signIndex[start] == null) {
      _signs = _displaySigns(text, start);
      _signIndex = {for (final (index, sign) in _signs.indexed) sign: index};
    }
    return _signIndex[start]!;
  }

  List<int> _displaySigns(String text, int start) {
    final signs = <int>[];
    var i = start;
    while (i < text.length) {
      if (i == 0 || text[i - 1] == '\n') {
        final fence = _fence.matchAsPrefix(text, i);
        if (fence != null) {
          i = _endOfFence(text, i + fence[1]!.length, fence);
          continue;
        }
      }
      if (text[i] == r'\') {
        i += 2;
      } else if (text[i] == '`') {
        final ticks = _backticks.matchAsPrefix(text, i)!;
        i = _endOfCode(text, ticks.end, ticks.end - i) ?? ticks.end;
      } else if (text.startsWith(r'$$', i)) {
        signs.add(i);
        i += 2;
      } else {
        i++;
      }
    }
    return signs;
  }

  /// End of the $$ formula opened at [start], or null if it is not closed.
  int? _endOfDisplayMath(String text, int start) {
    final closing = _displaySign
        .allMatches(text, start + 2)
        .where((match) => match[0] == r'$$')
        .firstOrNull;
    if (closing == null || closing.start == start + 2) return null;
    if (closing.start <= _endOfParagraph(text, start)) return closing.end;
    // There is a blank line before the closing $$. With an odd number of $$,
    // one of them was forgotten: this could be the start of another formula.
    final index = _indexOfSign(text, start);
    return (_signs.length - index).isEven ? _signs[index + 1] + 2 : null;
  }
}

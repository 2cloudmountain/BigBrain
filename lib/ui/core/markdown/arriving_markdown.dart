/// Longest unfinished formula that is hidden. A longer one is most likely not a
/// formula, but a dollar sign alone: better show it than hide the text after it.
const _maxHiddenLength = 600;

final _quotePrefix = RegExp(r'^ {0,3}>[ >]*');
final _fence = RegExp(r'^ {0,3}(`{3,}|~{3,})(.*)$');
final _blank = RegExp(r'^\s*$');

/// The start of a line whose meaning is not known yet: a title sign, a list
/// marker, a line of a table, a rule... "-" alone under a text would even turn
/// this text into a title.
final _loneMarker = RegExp(r'^\s*([-*+_=]+|#{1,6}|\d+[.)]?|`{1,2}|~{1,2})\s*$');

/// The first line of a callout before its end: its type, then its title, are
/// still arriving.
final _calloutStart = RegExp(r'^ {0,3}(> ?)+(\[(!.*)?)?$');

/// The part of [text] that can be shown while the rest of it is arriving.
///
/// An unfinished formula, callout title or table is left out until it is
/// complete: half of it would be drawn as an error, or as another kind of
/// block, a few times per second. A bold text is closed. An open code block
/// needs nothing: Markdown shows it as code until its end.
String arrivingMarkdown(String text) {
  // Where the last block starts: what comes before is complete.
  var blockStart = 0;
  String? fence;
  var offset = 0;
  for (final line in text.split('\n')) {
    final end = offset + line.length + 1;
    final content = line.replaceFirst(_quotePrefix, '');
    final mark = _fence.firstMatch(content);
    if (fence != null) {
      if (mark != null &&
          mark[1]!.startsWith(fence) &&
          mark[2]!.trim().isEmpty) {
        fence = null;
        blockStart = end;
      }
    } else if (mark != null) {
      fence = mark[1];
    } else if (_blank.hasMatch(content) && end <= text.length) {
      blockStart = end;
    }
    offset = end;
  }
  if (fence != null || blockStart >= text.length) return text;

  var last = text.substring(blockStart);
  final cut = _openFormula(last);
  if (cut != null && last.length - cut <= _maxHiddenLength) {
    last = last.substring(0, cut);
  }
  last = _withoutOpenLine(last);
  return text.substring(0, blockStart) + _closeMarks(last);
}

/// Where the formula that is not closed starts, or null. Same delimiters as
/// math_syntax.dart.
int? _openFormula(String text) {
  var i = 0;
  while (i < text.length) {
    switch (text[i]) {
      case r'\':
        i += 2;
      case '`':
        final end = text.indexOf('`', i + 1);
        if (end < 0) return null;
        i = end + 1;
      case r'$':
        final isDisplay = text.startsWith(r'$$', i);
        final end = _formulaEnd(text, i + (isDisplay ? 2 : 1), isDisplay);
        if (end != null) {
          i = end;
        } else if (isDisplay || !text.contains('\n', i)) {
          return i;
        } else {
          // $...$ stays on one line: this one is only a dollar.
          i++;
        }
      default:
        i++;
    }
  }
  return null;
}

/// The index after the closing sign, or null.
int? _formulaEnd(String text, int start, bool isDisplay) {
  for (var i = start; i < text.length; i++) {
    if (text[i] == r'\') {
      i++;
    } else if (text[i] == '\n' && !isDisplay) {
      return null;
    } else if (text[i] == r'$') {
      if (!isDisplay) return i + 1;
      if (text.startsWith(r'$$', i)) return i + 2;
      // The first half of the closing $$.
      if (i == text.length - 1) return null;
    }
  }
  return null;
}

String _withoutOpenLine(String block) {
  final start = block.lastIndexOf('\n') + 1;
  final line = block.substring(start);
  if (_calloutStart.hasMatch(line) ||
      _loneMarker.hasMatch(line.replaceFirst(_quotePrefix, ''))) {
    return block.substring(0, start);
  }
  // A table is only one once its second line (|---|---|) is there.
  final lines = block.split('\n');
  final firstRow = lines.indexWhere(_isTableRow);
  if (firstRow >= 0 && lines.length - firstRow <= 2) {
    return lines.take(firstRow).map((l) => '$l\n').join();
  }
  return block;
}

bool _isTableRow(String line) =>
    line.replaceFirst(_quotePrefix, '').trimLeft().startsWith('|');

final _heading = RegExp(r'^ {0,3}#{1,6}\s');
final _listItem = RegExp(r'^\s*([-*+]|\d+[.)])\s');
final _calloutTitle = RegExp(r'^ {0,3}(> ?)+\[!');

/// Where the text of the last line of [block] starts: a bold text or a code can
/// go on over several lines, but not from a list item to the next one.
int _lastTextStart(String block) {
  var start = 0;
  var offset = 0;
  String? previous;
  for (final line in block.split('\n')) {
    final content = line.replaceFirst(_quotePrefix, '');
    if (previous == null ||
        _listItem.hasMatch(content) ||
        _heading.hasMatch(content) ||
        _isTableRow(line) ||
        _calloutTitle.hasMatch(previous) ||
        _heading.hasMatch(previous.replaceFirst(_quotePrefix, ''))) {
      start = offset;
    }
    offset += line.length + 1;
    previous = line;
  }
  return start;
}

/// Closes the bold text or the code that is open at the end of [block].
String _closeMarks(String block) {
  // A formula can contain these signs: they are not marks there.
  final text = block
      .substring(_lastTextStart(block))
      .replaceAll(RegExp(r'\\.'), '')
      .replaceAll(RegExp(r'\$\$[^]+?\$\$|\$[^$\n]+\$'), '');
  final withoutCode = text.replaceAll(RegExp('`[^`]*`'), '');
  if (withoutCode.contains('`')) {
    return block.endsWith('`')
        ? block.substring(0, block.length - 1)
        : '$block`';
  }
  if ('**'.allMatches(withoutCode).length.isOdd) {
    final trimmed = block.trimRight();
    return trimmed.endsWith('**')
        ? trimmed.substring(0, trimmed.length - 2)
        : trimmed.endsWith('*')
        ? '$trimmed*'
        : '$trimmed**';
  }
  return block;
}

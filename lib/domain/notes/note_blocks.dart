/// A quote or an element of a list, around a line.
class _Container {
  _Container.quote() : indent = null;
  _Container.item(int this.indent);

  /// How far the text of an element of a list starts, after the text of what is
  /// around it. null for a quote, which has a ">" instead.
  final int? indent;

  /// True if a quote is a callout.
  bool isCallout = false;
}

/// Follows the quotes and the lists of a note, line by line, to find the code
/// made only of four spaces at the start of its lines.
///
/// These spaces come after the ">" of the quotes and the indent of the lists
/// ("- a", then "      code"). They are not a code inside a paragraph.
class NoteBlocks {
  NoteBlocks({required this.isCourse});

  /// In a course, the first line without its ">" ends a callout. Obsidian
  /// accepts to forget it in the middle of a paragraph.
  final bool isCourse;

  /// True if the last line is a text that the next one can go on with. To set
  /// after a formula or a code on several lines, which this class does not see.
  bool isInParagraph = false;

  /// Nobody writes so many quotes one inside another: a line of a million ">"
  /// must not take minutes.
  static const _maxDepth = 50;

  final _containers = <_Container>[];
  var _isAfterBlank = true;
  // The title of a callout is not a part of the text under it, but Obsidian
  // accepts to forget the ">" of this text.
  var _isAfterTitle = false;
  // "-" alone: its text can be on the next line, but not after a blank one.
  var _isEmptyItem = false;

  // The place in the line: the next character, its column (a tab goes on to the
  // next multiple of 4), and the column where the current container starts. They
  // are different in the middle of a tab.
  var _line = '';
  var _index = 0;
  var _indexColumn = 0;
  var _column = 0;

  static const _quote = '>';
  static final _heading = RegExp(r'#{1,6}(?:[ \t]|$)');
  static final _rule = RegExp(
    r'(?:(?:-[ \t]*){3,}|(?:\*[ \t]*){3,}|(?:_[ \t]*){3,})$',
  );
  static final _item = RegExp(r'(?:[-*+]|(\d{1,9})[.)])(?=[ \t]|$)');
  static final _itemWithText = RegExp(r'(?:[-*+]|(\d{1,9})[.)])(?=[ \t]+\S)');

  static final _fence = RegExp(r'`{3,}[^`]*$|~{3,}');
  static final _callout = RegExp(r'\[![^\]]+\]');

  /// Reads the next [line]. Returns where its code starts, with its four spaces,
  /// or null if it has none.
  int? read(String line) {
    _line = line;
    _index = _indexColumn = _column = 0;
    final isInside = _enterContainers();
    final goesOn = !isInside && _goesOn();
    _isAfterBlank = _isBlank;
    _isAfterTitle = false;
    if (goesOn) return null;

    var isNewQuote = false;
    while (_containers.length < _maxDepth && _indent < 4 && !_isBlank) {
      if (_isAt(_quote)) {
        _enterQuote();
        _containers.add(_Container.quote());
        isNewQuote = true;
      } else if (_isAt(_heading) || _isAt(_rule)) {
        isInParagraph = false;
        return null;
      } else if (_itemHere case final item?) {
        _enterItem(item);
        isNewQuote = false;
      } else {
        break;
      }
      isInParagraph = false;
    }

    if (_isBlank) {
      isInParagraph = false;
      return null;
    }
    if (!isInParagraph && _indent >= 4) return _index;
    isInParagraph = true;
    final quote = _containers.lastOrNull;
    if (quote != null && quote.indent == null && _isAt(_callout)) {
      quote.isCallout = true;
      if (isNewQuote) {
        _isAfterTitle = true;
        isInParagraph = false;
      }
    }
    return null;
  }

  /// The place of the text after the spaces at the current place.
  int get _textStart {
    var i = _index;
    while (i < _line.length && _isSpace(i)) {
      i++;
    }
    return i;
  }

  /// True if there is no text left in the line.
  bool get _isBlank => _textStart == _line.length;

  /// True if the text left in the line starts with [pattern].
  bool _isAt(Pattern pattern) =>
      pattern.matchAsPrefix(_line, _textStart) != null;

  /// The number of columns before this text.
  int get _indent {
    var column = _indexColumn;
    for (var i = _index; i < _line.length && _isSpace(i); i++) {
      column = _after(i, column);
    }
    return column - _column;
  }

  bool _isSpace(int index) => _line[index] == ' ' || _line[index] == '\t';

  /// The column after the character at [index], which is at [column].
  int _after(int index, int column) =>
      _line[index] == '\t' ? column + 4 - column % 4 : column + 1;

  void _skipColumns(int count) {
    _column += count;
    while (_index < _line.length && _isSpace(_index)) {
      final next = _after(_index, _indexColumn);
      if (next > _column) return;
      _index++;
      _indexColumn = next;
    }
  }

  /// Goes after the spaces and the next [count] characters.
  void _skipSign(int count) {
    _skipColumns(_indent);
    _index += count;
    _indexColumn += count;
    _column = _indexColumn;
  }

  /// Goes through the containers of the line above that are also around this
  /// one. Returns false if it is not in all of them: see [_goesOn].
  bool _enterContainers() {
    if (_line.trim().isEmpty && _isEmptyItem) _containers.removeLast();
    _isEmptyItem = false;
    for (final (index, container) in _containers.indexed) {
      final indent = container.indent;
      if (indent == null) {
        if (_indent < 4 && _isAt(_quote)) {
          _enterQuote();
          continue;
        }
      } else if (_isBlank) {
        continue;
      } else if (_indent >= indent) {
        _skipColumns(indent);
        continue;
      }
      _missed = index;
      return false;
    }
    return true;
  }

  /// The first container that the current line is not in.
  var _missed = 0;

  /// True if the line goes on with the text above, without the sign of its quote
  /// or the indent of its list. Otherwise, the containers it is not in are over.
  bool _goesOn() {
    final isInQuote = _containers[_missed].indent == null;
    final isNewBlock =
        _isBlank ||
        _indent < 4 &&
            [
              _quote,
              _heading,
              _rule,
              _fence,
              // For Obsidian, "-" alone under a quote goes on with its text.
              isInQuote && !isCourse ? _itemWithText : _item,
            ].any(_isAt);
    final isAfterText = isInQuote
        ? (isInParagraph || _isAfterTitle) &&
              !(isCourse && _containers.skip(_missed).any((c) => c.isCallout))
        // The reader is less strict with a list.
        : !_isAfterBlank;
    if (!isNewBlock && isAfterText) return isInParagraph = true;
    _containers.length = _missed;
    return isInParagraph = false;
  }

  void _enterQuote() {
    _skipSign(1);
    if (_index < _line.length && _isSpace(_index)) _skipColumns(1);
  }

  /// The sign of a list at the current place, or null.
  Match? get _itemHere {
    if (!isInParagraph) return _item.matchAsPrefix(_line, _textStart);
    // Under a text, "-" alone or "2." is only a text, except in a list.
    final item = _itemWithText.matchAsPrefix(_line, _textStart);
    final isInList = _containers.lastOrNull?.indent != null;
    return isInList || item?[1] == null || item?[1] == '1' ? item : null;
  }

  void _enterItem(Match item) {
    final start = _column;
    _skipSign(item.end - item.start);
    final spaces = _indent;
    _isEmptyItem = _isBlank;
    // With more than four spaces, all but the first one are a code.
    _skipColumns(_isEmptyItem || spaces > 4 ? 1 : spaces);
    _containers.add(_Container.item(_column - start));
  }
}

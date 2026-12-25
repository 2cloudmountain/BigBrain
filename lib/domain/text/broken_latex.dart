/// True if [text], read from a JSON answer, contains what is left of a LaTeX
/// command whose \ was not doubled.
///
/// JSON has its own codes: \t is a tab, \b a backspace, \f a form feed and
/// \r a carriage return. So "\times" (instead of "\\times") is read as a
/// tab followed by "imes": no JSON error, but a ruined formula.
///
/// Still accepted: \n (a normal line break), \r\n, and tabs at the start of
/// a line (indented code). "\neq" cannot be detected: it looks like a line
/// break followed by "eq".
bool hasBrokenLatex(String text) => _brokenLatex.hasMatch(text);

final _brokenLatex = RegExp(
  r'[\x00-\x08\x0B\x0C\x0E-\x1F]|\r(?!\n)|(?<=[^\n\t])\t',
);

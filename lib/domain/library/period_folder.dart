import '../models/subject.dart';
import '../models/subject_tree.dart';
import '../text/french_order.dart';

/// True if [name] is the one of a period of studies (a year, a semester...),
/// and not of a subject or a chapter: "L1", "Semestre 2", "2026-2027", "MPSI".
///
/// Only a guess, from the name: capitals, accents and spaces are ignored. A
/// wrong one only changes how the folder opens (see [FolderScreens]).
bool isPeriodName(String name) {
  final text = simplifyFrench(name).trim().replaceAll(_spaces, ' ');
  if (_period.hasMatch(text)) return true;
  // "2026-2027": two years that follow each other, not "2001-2010".
  final years = _schoolYear.firstMatch(text);
  if (years == null) return false;
  final start = int.parse(years[1]!);
  final end = int.parse(years[2]!);
  final follows = end == start + 1 || end == (start + 1) % 100;
  final rest = years[3];
  return follows && (rest == null || isPeriodName(rest));
}

final _spaces = RegExp(r'\s+');

/// A school year, then maybe another period: "2026-2027 L2".
final _schoolYear = RegExp(
  r'^(20\d\d) ?[-–—/] ?(20\d\d|\d\d)(?:[ :–—-]+(.+))?$',
);

/// "1re", "2e", "3eme", "premiere"...
const _ordinal =
    '(?:[1-9] ?(?:ere|er|re|eme|e|nde|nd|de)|premiere?|seconde?|deuxieme|'
    'troisieme|quatrieme|cinquieme|sixieme)';

/// Anything after a name that is clear enough: "L1 - Info", "S1 (automne)".
const _anything = r'(?:[ :,(/–—-].*)?';

/// Only a year after a name that could also start the one of a chapter.
const _year = r'(?: ?[(,–—-]? ?20\d\d(?: ?[-–—/] ?(?:20)?\d\d)?\)?)?';

final _period = RegExp(
  '^(?:${[
    // Higher education.
    '(?:l ?[1-3]|m ?[12])(?: ?[-/]? ?s ?\\d)?$_anything',
    '(?:licence|master|bachelor) ?[1-5]$_anything',
    '(?:but|bts|dut)(?: [a-z]+)? ?[1-3]$_anything',
    'b[1-3]$_year',
    '[1-5]a$_year',
    // Semesters.
    's ?(?:[1-9]|10)$_anything',
    '(?:semestre|trimestre)$_anything',
    '$_ordinal (?:semestre|trimestre)$_anything',
    // Years.
    '$_ordinal annee$_anything',
    'annee ?[1-6]$_anything',
    '(?:annee(?: scolaire| universitaire)? ?)20\\d\\d$_anything',
    r'20\d\d',
    // Secondary school: alone, or with the name of a class. "Première Guerre
    // mondiale" is a chapter.
    '(?:seconde|premiere|terminale|2n?de|1e?re|tle)'
        '(?: (?:[a-z]?\\d{1,2}|[a-z]|es|stmg|sti2d|st2s|stl|generale|'
        'technologique|professionnelle))?$_year',
    // Preparatory classes: "MP*", "PCSI 2".
    '(?:mpsi|mp2i|pcsi|ptsi|bcpst|tsi|ecg|hypokhagne|khagne)'
        '(?: ?\\d{1,3})?$_year',
    // Not "MP3".
    '(?:mpi|mp|psi|pc|pt) ?\\*?(?: \\d{1,3})?$_year',
    'maths? (?:sup|spe)$_year',
  ].join('|')})\$',
);

/// How a folder opens, from its name and from what it contains.
extension FolderScreens on SubjectTree {
  /// True if [folder] opens its own screen: a semester, or a year that directly
  /// contains subjects. The others unfold in place: the subjects, the chapters,
  /// and a year that contains semesters.
  bool hasOwnScreen(Subject folder) =>
      isPeriodName(folder.name) &&
      !childrenOf(folder.id).any((child) => isPeriodName(child.name));

  /// The folder [id], or else the closest one around it, that has its own
  /// screen. Null: the root.
  Subject? closestWithScreen(int? id) =>
      id == null ? null : pathTo(id).where(hasOwnScreen).lastOrNull;
}

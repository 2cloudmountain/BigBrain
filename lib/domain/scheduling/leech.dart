import '../models/card_phase.dart';
import '../models/review_grade.dart';

/// Leeches: the cards that are always forgotten, with the default settings of
/// Anki. They are only marked, never suspended by the app.
///
/// The behaviour comes from the Anki manual:
/// https://docs.ankiweb.net/leeches.html
/// The manual says that they are suspended too, but since then the default of
/// Anki (checked with 26.11) has become "tag only".

/// Number of lapses from which a card is a leech.
const int leechThreshold = 8;

/// True if the answer is a lapse: a known card was forgotten. Failing a card
/// that is still in its steps does not count.
bool isLapse(CardPhase phaseBefore, ReviewGrade grade) =>
    phaseBefore == CardPhase.review && grade == ReviewGrade.again;

/// True if a card forgotten [lapses] times must be marked.
bool isLeech(int lapses) => lapses >= leechThreshold;

/// True if the user must be told when a card reaches [lapses]: at the
/// threshold, then every half threshold (8, 12, 16...).
bool isLeechAlert(int lapses) =>
    isLeech(lapses) && (lapses - leechThreshold) % (leechThreshold ~/ 2) == 0;

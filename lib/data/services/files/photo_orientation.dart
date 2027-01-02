/// One line of text found in a picture.
class ReadLine {
  const ReadLine(this.words, {required this.angle});

  final List<ReadWord> words;

  /// In degrees, between -180 and 180: 0 for a line that reads from left to
  /// right, 180 for one that is upside down. null if it is not known.
  final double? angle;
}

class ReadWord {
  const ReadWord(this.text, {required this.confidence});

  final String text;

  /// Between 0 and 1. null if it is not known.
  final double? confidence;
}

/// Lines are not perfectly flat in a photo taken by hand.
const _maxTilt = 30;

/// Under it, what is read is often made up from a drawing or from letters on
/// their side.
const _minConfidence = 0.5;

/// What it takes to turn a photo. Turning a right photo by mistake is worse
/// than leaving a wrong one: when in doubt, nothing is done.
const _minWords = 5;
const _minScore = 20.0;
const _minMargin = 3.0;

/// From here, the photo is the right way up without looking further.
const _clearWords = 10;
const _clearScore = 60.0;

final _latinLetter = RegExp(r'\p{Script=Latin}', unicode: true);
final _vowel = RegExp('[aeiouyàâäéèêëîïôöùûüœæ]', caseSensitive: false);

/// Typical of letters read upside down: "uoIssnH".
final _capitalInside = RegExp(r'\p{Ll}\p{Lu}', unicode: true);

int _letterCount(String text) => _latinLetter.allMatches(text).length;

bool _isPlausible(String word) {
  final letters = _letterCount(word);
  return letters >= 3 &&
      letters >= word.length * 0.7 &&
      _vowel.hasMatch(word) &&
      !_capitalInside.hasMatch(word);
}

/// How much text reads normally, from left to right: the letters of the
/// plausible words, each weighted by the confidence of its word.
///
/// A line in another direction does not count, even if it is well read: the
/// recognizer can read upside-down text too.
({int words, double score}) _measure(List<ReadLine> lines) {
  var words = 0;
  var score = 0.0;
  for (final line in lines) {
    final angle = line.angle;
    if (angle == null || angle.abs() > _maxTilt) continue;
    for (final word in line.words) {
      final confidence = word.confidence ?? 0;
      if (confidence < _minConfidence || !_isPlausible(word.text)) continue;
      words++;
      score += confidence * _letterCount(word.text);
    }
  }
  return (words: words, score: score);
}

/// True if so much text reads normally that the photo needs no turn.
bool isClearlyUpright(List<ReadLine> lines) {
  final (:words, :score) = _measure(lines);
  return words >= _clearWords && score >= _clearScore;
}

/// By how many quarter turns clockwise to turn a photo, 0 to 3.
///
/// [readings]: what was read in the photo as it is, then after 1, 2 and 3
/// quarter turns. 0 unless one of them is clearly better than all the others.
int chooseQuarterTurns(List<List<ReadLine>> readings) {
  assert(readings.length == 4);
  final measures = readings.map(_measure).toList();
  var best = 0;
  for (var turns = 1; turns < measures.length; turns++) {
    if (measures[turns].score > measures[best].score) best = turns;
  }
  final (:words, :score) = measures[best];
  if (words < _minWords || score < _minScore) return 0;
  for (final (turns, other) in measures.indexed) {
    if (turns != best && score < other.score * _minMargin) return 0;
  }
  return best;
}

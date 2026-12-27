/// Answer chosen by the user after flipping a card during a review session.
///
/// French button labels belong to the UI, not here.
enum ReviewGrade {
  /// Did not remember the answer (UI button: "À revoir").
  again(1),

  /// Remembered, but with difficulty (UI button: "Difficile").
  hard(3),

  /// Remembered normally (UI button: "Bien").
  good(4),

  /// Remembered effortlessly (UI button: "Facile").
  easy(5);

  const ReviewGrade(this.quality);

  /// Number saved in the history and in the backups. It is the SM-2 score of
  /// the first versions of the app, kept so that old rows stay readable.
  final int quality;

  /// Number of this grade in the FSRS formulas: 1, 2, 3 or 4.
  int get fsrsRating => index + 1;
}

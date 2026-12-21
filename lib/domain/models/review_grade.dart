/// Answer chosen by the user after flipping a card during a review session.
///
/// Each value holds its SM-2 quality score ([quality]), from 1 (forgotten) to
/// 5 (effortless). French button labels belong to the UI (step 2.3), not here.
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

  /// SM-2 quality score (q) used by the scheduler.
  final int quality;
}

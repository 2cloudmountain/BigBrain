/// Current spaced repetition state of one card.
///
/// The scheduler (step 2.2) reads it and computes the next one after each
/// review. The history of past reviews is not here: it is in Review.
class ReviewState {
  const ReviewState({
    required this.repetitions,
    required this.intervalDays,
    required this.easeFactor,
    required this.dueAt,
  });

  /// Number of successful reviews in a row (0 for a new card).
  final int repetitions;

  /// Days to wait before the next review.
  final int intervalDays;

  /// SM-2 ease factor: the bigger, the faster the intervals grow.
  final double easeFactor;

  /// Date (UTC) from which the card must be reviewed again.
  final DateTime dueAt;
}

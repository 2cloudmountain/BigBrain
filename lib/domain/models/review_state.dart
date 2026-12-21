/// Current spaced repetition state of one card.
///
/// Immutable: all fields are final. To get an updated state after a review,
/// the scheduler builds a new [ReviewState] (or calls [copyWith]). The history
/// of past reviews is not here: it is in Review.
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

  /// Returns a new [ReviewState] with only the given fields replaced.
  ///
  /// Any parameter left null keeps its current value.
  ReviewState copyWith({
    int? repetitions,
    int? intervalDays,
    double? easeFactor,
    DateTime? dueAt,
  }) {
    return ReviewState(
      repetitions: repetitions ?? this.repetitions,
      intervalDays: intervalDays ?? this.intervalDays,
      easeFactor: easeFactor ?? this.easeFactor,
      dueAt: dueAt ?? this.dueAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ReviewState &&
            repetitions == other.repetitions &&
            intervalDays == other.intervalDays &&
            easeFactor == other.easeFactor &&
            dueAt == other.dueAt;
  }

  @override
  int get hashCode => Object.hash(repetitions, intervalDays, easeFactor, dueAt);

  @override
  String toString() {
    return 'ReviewState('
        'repetitions: $repetitions, '
        'intervalDays: $intervalDays, '
        'easeFactor: $easeFactor, '
        'dueAt: $dueAt)';
  }
}

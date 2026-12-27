import '../models/review_grade.dart';
import '../models/review_state.dart';

/// Contract for a spaced repetition scheduling algorithm.
///
/// Review sessions only depend on [Scheduler], never directly on a specific
/// implementation: another algorithm can replace it without touching them.
abstract interface class Scheduler {
  /// Computes the next [ReviewState] from the current [state], the user's
  /// [grade], and the review date [now].
  ///
  /// Always gives the same result for the same values, so that a grade button
  /// can show in advance what will be saved. [cardId] makes the small random
  /// part of the intervals different for each card.
  ReviewState schedule(
    ReviewState state,
    ReviewGrade grade,
    DateTime now, {
    required int cardId,
  });
}

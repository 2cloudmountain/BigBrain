import '../models/review_grade.dart';
import '../models/review_state.dart';

/// Contract for a spaced repetition scheduling algorithm.
///
/// This interface exists so another algorithm (such as FSRS in v2) can replace
/// SM-2 without touching the rest of the app: review sessions only depend on
/// [Scheduler], never directly on a specific implementation.
abstract interface class Scheduler {
  /// Computes the next [ReviewState] from the current [state], the user's
  /// [grade], and the review date [now].
  ReviewState schedule(ReviewState state, ReviewGrade grade, DateTime now);
}

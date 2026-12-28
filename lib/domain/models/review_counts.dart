import 'dart:math' as math;

/// What one course has to review today, before the daily limit of new cards.
typedef CourseReviewCounts = ({int due, int newCards});

/// What each course of one subject, or of the folders inside it, has to review
/// today.
class SubjectReviewCounts {
  const SubjectReviewCounts({
    required this.byCourse,
    required this.newCardsIntroducedToday,
  });

  /// Counts by course id. A course without any card is not in it.
  final Map<int, CourseReviewCounts> byCourse;

  /// New cards already seen today, in the whole app: the daily limit is
  /// shared by all the subjects.
  final int newCardsIntroducedToday;

  CourseReviewCounts ofCourse(int courseId) =>
      byCourse[courseId] ?? (due: 0, newCards: 0);

  /// New cards that can still be introduced today.
  int remainingNewCards(int newCardsPerDay) =>
      math.max(0, newCardsPerDay - newCardsIntroducedToday);

  /// Number of cards in a review session of [courseIds]. The limit applies to
  /// the whole session, so this is not the sum of one session per course.
  int sessionSize(Iterable<int> courseIds, {required int newCardsPerDay}) {
    var due = 0;
    var newCards = 0;
    for (final counts in courseIds.map(ofCourse)) {
      due += counts.due;
      newCards += counts.newCards;
    }
    return due + math.min(newCards, remainingNewCards(newCardsPerDay));
  }
}

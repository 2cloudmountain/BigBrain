import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:drift/drift.dart' show Value;

/// Adds [count] answers to the history of a card: by default, lapses.
Future<void> addReviews(
  AppDatabase db,
  int cardId,
  int count, {
  CardPhase? phaseBefore = CardPhase.review,
  ReviewGrade grade = ReviewGrade.again,
}) => db.batch(
  (batch) => batch.insertAll(db.reviews, [
    for (var i = 0; i < count; i++)
      ReviewsCompanion.insert(
        cardId: cardId,
        reviewedAt: DateTime.utc(2026, 1, 1 + i),
        grade: grade.quality,
        intervalBeforeDays: 1,
        intervalAfterDays: 1,
        phaseBefore: Value(phaseBefore),
      ),
  ]),
);

/// Turns a card into a known one, to review since [dueAt].
Future<void> makeKnown(AppDatabase db, int cardId, DateTime dueAt) =>
    (db.update(db.cards)..where((c) => c.id.equals(cardId))).write(
      CardsCompanion(
        phase: const Value(CardPhase.review),
        scheduledDays: const Value(5),
        stability: const Value(5),
        difficulty: const Value(5),
        lastReviewedAt: Value(dueAt.toUtc().subtract(const Duration(days: 5))),
        dueAt: Value(dueAt.toUtc()),
      ),
    );

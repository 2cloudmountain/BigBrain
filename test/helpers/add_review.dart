import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:drift/drift.dart' show Value;

/// Adds a row to the history, as CardRepository.saveReview does, without
/// changing the card.
Future<int> addReview(AppDatabase db, ReviewsCompanion review) async {
  final id = await db.into(db.reviews).insert(review);
  if (review.phaseBefore.value == CardPhase.newCard) {
    await db
        .into(db.cardIntroductions)
        .insert(
          CardIntroductionsCompanion.insert(
            reviewId: Value(id),
            introducedAt: review.reviewedAt.value,
          ),
        );
  }
  return id;
}

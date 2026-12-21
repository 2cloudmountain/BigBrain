import 'package:drift/drift.dart';

import '../../domain/models/card.dart';
import '../../domain/models/card_draft.dart';
import '../../domain/models/review_state.dart';
import '../services/database/app_database.dart';

/// The only way for the rest of the app to read and change cards.
class CardRepository {
  CardRepository(this._db);

  final AppDatabase _db;

  /// Cards of one course, in the order they were added.
  Stream<List<Card>> watchCardsOfCourse(int courseId) {
    final query = _db.select(_db.cards)
      ..where((c) => c.courseId.equals(courseId))
      ..orderBy([(c) => OrderingTerm.asc(c.id)]);
    return query.watch().map((rows) => rows.map(_toCard).toList());
  }

  /// Cards of all courses of one subject, sorted by course title then by
  /// card id. Suspended cards are included (used by Browse mode).
  Stream<List<Card>> watchCardsOfSubject(int subjectId) {
    final query =
        _db.select(_db.cards).join([
            innerJoin(
              _db.courses,
              _db.courses.id.equalsExp(_db.cards.courseId),
            ),
          ])
          ..where(_db.courses.subjectId.equals(subjectId))
          ..orderBy([
            OrderingTerm.asc(_db.courses.title),
            OrderingTerm.asc(_db.cards.id),
          ]);
    return query.watch().map(
      (rows) => rows.map((row) => _toCard(row.readTable(_db.cards))).toList(),
    );
  }

  /// Saves new cards for a course. They are due right away: a new card
  /// is shown at the next review session.
  ///
  /// batch sends all insertions together: faster, and if one fails, none
  /// is saved.
  Future<void> addCards(int courseId, List<CardDraft> drafts) async {
    final now = DateTime.now().toUtc();
    await _db.batch((batch) {
      batch.insertAll(_db.cards, [
        for (final draft in drafts)
          CardsCompanion.insert(
            courseId: courseId,
            type: draft.type,
            context: draft.context,
            front: draft.front,
            back: draft.back,
            flag: Value(draft.flag),
            dueAt: now,
          ),
      ]);
    });
  }

  static Card _toCard(CardRow row) {
    return Card(
      id: row.id,
      courseId: row.courseId,
      type: row.type,
      context: row.context,
      front: row.front,
      back: row.back,
      flag: row.flag,
      suspended: row.suspended,
      reviewState: ReviewState(
        repetitions: row.repetitions,
        intervalDays: row.intervalDays,
        easeFactor: row.easeFactor,
        dueAt: row.dueAt,
      ),
    );
  }
}

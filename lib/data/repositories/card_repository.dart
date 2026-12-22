import 'package:drift/drift.dart';

import '../../domain/models/card.dart';
import '../../domain/models/card_draft.dart';
import '../../domain/models/review_grade.dart';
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

  /// Due cards whose `dueAt` is strictly before [before] (typically the end of
  /// the phone's local calendar day, converted to UTC), ordered by `dueAt`
  /// then card id.
  ///
  /// A card is due when it is not suspended, has already been reviewed at least
  /// once (`intervalDays > 0` — a new card has `intervalDays == 0`, and after
  /// any review SM-2 always sets `intervalDays >= 1`), and `dueAt < before`.
  ///
  /// When [subjectId] is provided, only cards belonging to courses of that
  /// subject are returned.
  Future<List<Card>> getDueCards({
    int? subjectId,
    required DateTime before,
  }) async {
    final beforeUtc = before.toUtc();
    if (subjectId == null) {
      final query = _db.select(_db.cards)
        ..where(
          (c) =>
              c.suspended.equals(false) &
              c.intervalDays.isBiggerThanValue(0) &
              c.dueAt.isSmallerThanValue(beforeUtc),
        )
        ..orderBy([
          (c) => OrderingTerm.asc(c.dueAt),
          (c) => OrderingTerm.asc(c.id),
        ]);
      final rows = await query.get();
      return rows.map(_toCard).toList();
    }

    final query =
        _db.select(_db.cards).join([
            innerJoin(
              _db.courses,
              _db.courses.id.equalsExp(_db.cards.courseId),
            ),
          ])
          ..where(
            _db.cards.suspended.equals(false) &
                _db.cards.intervalDays.isBiggerThanValue(0) &
                _db.cards.dueAt.isSmallerThanValue(beforeUtc) &
                _db.courses.subjectId.equals(subjectId),
          )
          ..orderBy([
            OrderingTerm.asc(_db.cards.dueAt),
            OrderingTerm.asc(_db.cards.id),
          ]);
    final rows = await query.get();
    return rows.map((row) => _toCard(row.readTable(_db.cards))).toList();
  }

  /// New (never reviewed), non-suspended cards, ordered by course title then
  /// card id, capped at [limit].
  ///
  /// A card is considered new when `intervalDays == 0`: after any review (even
  /// "again"), SM-2 produces an interval of at least 1 day, so this condition
  /// matches cards never reviewed before.
  ///
  /// Returns an empty list if [limit] is 0 or negative.
  Future<List<Card>> getNewCards({int? subjectId, required int limit}) async {
    if (limit <= 0) return const [];

    var predicate =
        _db.cards.suspended.equals(false) & _db.cards.intervalDays.equals(0);
    if (subjectId != null) {
      predicate = predicate & _db.courses.subjectId.equals(subjectId);
    }

    final query =
        _db.select(_db.cards).join([
            innerJoin(
              _db.courses,
              _db.courses.id.equalsExp(_db.cards.courseId),
            ),
          ])
          ..where(predicate)
          ..orderBy([
            OrderingTerm.asc(_db.courses.title),
            OrderingTerm.asc(_db.cards.id),
          ])
          ..limit(limit);
    final rows = await query.get();
    return rows.map((row) => _toCard(row.readTable(_db.cards))).toList();
  }

  /// Number of new cards reviewed for the first time at or after [since] (UTC).
  ///
  /// Because a new card has `intervalDays == 0` before its first answer and
  /// `>= 1` afterwards, each new card creates exactly one row in `reviews` with
  /// `intervalBeforeDays == 0`. Counting those rows since the start of the
  /// local day tells us how many new cards have already been introduced today.
  Future<int> countNewCardsReviewedSince(DateTime since) async {
    final sinceUtc = since.toUtc();
    final count = _db.reviews.id.count();
    final query = _db.selectOnly(_db.reviews)
      ..addColumns([count])
      ..where(
        _db.reviews.intervalBeforeDays.equals(0) &
            _db.reviews.reviewedAt.isBiggerOrEqualValue(sinceUtc),
      );
    final row = await query.getSingle();
    return row.read(count) ?? 0;
  }

  /// Saves one review answer in a single Drift transaction: updates the card's
  /// review state and inserts a row into the `reviews` history.
  ///
  /// Both writes happen inside `_db.transaction` so either BOTH succeed or
  /// NEITHER is kept: if inserting the review row fails, SQLite rolls back the
  /// card update automatically and the database stays consistent.
  Future<void> saveReview({
    required Card card,
    required ReviewState newState,
    required ReviewGrade grade,
    required DateTime reviewedAt,
  }) {
    return _db.transaction(() async {
      await (_db.update(_db.cards)..where((c) => c.id.equals(card.id))).write(
        CardsCompanion(
          repetitions: Value(newState.repetitions),
          intervalDays: Value(newState.intervalDays),
          easeFactor: Value(newState.easeFactor),
          dueAt: Value(newState.dueAt.toUtc()),
        ),
      );
      await _db
          .into(_db.reviews)
          .insert(
            ReviewsCompanion.insert(
              cardId: card.id,
              reviewedAt: reviewedAt.toUtc(),
              grade: grade.quality,
              intervalBeforeDays: card.reviewState.intervalDays,
              intervalAfterDays: newState.intervalDays,
            ),
          );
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

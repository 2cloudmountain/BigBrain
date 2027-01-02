import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../domain/models/card.dart';
import '../../domain/models/card_draft.dart';
import '../../domain/models/card_phase.dart';
import '../../domain/models/memory_state.dart';
import '../../domain/models/review_counts.dart';
import '../../domain/models/review_grade.dart';
import '../../domain/models/review_state.dart';
import '../../domain/text/french_order.dart';
import '../services/database/app_database.dart';
import '../services/database/subject_subtree.dart';

/// Opaque snapshot of a deleted card and its review history.
///
/// Returned by [CardRepository.deleteCard] and passed back to
/// [CardRepository.restoreCard] to undo a deletion, without exposing Drift row
/// classes to the rest of the app.
class DeletedCard {
  const DeletedCard._(this._card, this._reviews);

  final CardRow _card;
  final List<ReviewRow> _reviews;
}

/// The only way for the rest of the app to read and change cards.
class CardRepository {
  CardRepository(this._db);

  final AppDatabase _db;

  /// Cards of one course, in the order they were added.
  Stream<List<Card>> watchCardsOfCourse(int courseId) {
    final query = _db.select(_db.cards)
      ..where((c) => c.courseId.equals(courseId))
      ..orderBy([(c) => OrderingTerm.asc(c.id)]);
    return query
        .addColumns([_lapses])
        .watch()
        .map((rows) => rows.map(_readCard).toList());
  }

  /// Cards of all courses of one subject and of the folders inside it. The
  /// subfolders come first (see SubjectTree.inCourseOrder); inside each folder,
  /// the cards are sorted by course title then by card id. Suspended cards are
  /// included (used by Browse mode).
  Stream<List<Card>> watchCardsOfSubject(int subjectId) {
    final query = _db.select(_db.cards).join([_courseOfCard()])
      ..addColumns([_db.courses.title, _db.courses.subjectId, _lapses])
      ..where(isInSubtree(_db, _db.courses.subjectId, subjectId));
    return query.watch().asyncMap((rows) async {
      final entries = [
        for (final row in rows)
          (
            title: row.read(_db.courses.title)!,
            subjectId: row.read(_db.courses.subjectId)!,
            card: _readCard(row),
          ),
      ];
      final tree = subjectTreeOf(await _db.select(_db.subjects).get());
      final folderRank = {
        for (final (rank, subject) in tree.inCourseOrder.indexed)
          subject.id: rank,
      };
      // Sorted in Dart: SQLite would put "Chapitre 10" before "Chapitre 2".
      // Comparing titles is slow and many cards share the same one: each title
      // is ranked once, then the cards only compare numbers.
      final titles = {for (final entry in entries) entry.title}.toList()
        ..sort(compareFrench);
      final titleRank = {
        for (final (rank, title) in titles.indexed) title: rank,
      };
      entries.sort((a, b) {
        // 0 for a folder deleted between the two queries: the Stream is about
        // to emit again.
        final byFolder = (folderRank[a.subjectId] ?? 0).compareTo(
          folderRank[b.subjectId] ?? 0,
        );
        if (byFolder != 0) return byFolder;
        final byTitle = titleRank[a.title]!.compareTo(titleRank[b.title]!);
        return byTitle != 0 ? byTitle : a.card.id.compareTo(b.card.id);
      });
      return [for (final entry in entries) entry.card];
    });
  }

  /// Links each card to its course, to filter by subject. useColumns: false
  /// because the course itself is not needed: without it, its whole text would
  /// be read again with every card.
  Join _courseOfCard() => innerJoin(
    _db.courses,
    _db.courses.id.equalsExp(_db.cards.courseId),
    useColumns: false,
  );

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
  /// the review day, see ReviewDay), ordered by `dueAt`
  /// then card id.
  ///
  /// A card is due when it is not suspended, has already been answered at least
  /// once (it is no longer in [CardPhase.newCard]), and `dueAt < before`. This
  /// includes the cards still in their learning steps.
  ///
  /// When [subjectId] is provided, only cards belonging to courses of that
  /// subject, or of the folders inside it, are returned. When [courseIds] is
  /// provided, only cards of those courses are returned; ids of deleted courses
  /// are ignored.
  Future<List<Card>> getDueCards({
    int? subjectId,
    List<int>? courseIds,
    required DateTime before,
  }) async {
    final beforeUtc = before.toUtc();
    if (subjectId == null && courseIds == null) {
      final query = _db.select(_db.cards)
        ..where((c) => _isDueCard(c, beforeUtc))
        ..orderBy([
          (c) => OrderingTerm.asc(c.dueAt),
          (c) => OrderingTerm.asc(c.id),
        ]);
      final rows = await query.addColumns([_lapses]).get();
      return rows.map(_readCard).toList();
    }

    final query = _db.select(_db.cards).join([_courseOfCard()])
      ..addColumns([_lapses])
      ..where(
        _isDueCard(_db.cards, beforeUtc) & _isInReview(subjectId, courseIds),
      )
      ..orderBy([
        OrderingTerm.asc(_db.cards.dueAt),
        OrderingTerm.asc(_db.cards.id),
      ]);
    final rows = await query.get();
    return rows.map(_readCard).toList();
  }

  /// New (never reviewed), non-suspended cards, in the order they were added
  /// (course after course, as in Anki), capped at [limit].
  ///
  /// The history does not matter: a card reviewed with SM-2, before FSRS, is
  /// new again.
  ///
  /// [subjectId] and [courseIds] filter the cards as in [getDueCards].
  ///
  /// Returns an empty list if [limit] is 0 or negative.
  Future<List<Card>> getNewCards({
    int? subjectId,
    List<int>? courseIds,
    required int limit,
  }) async {
    if (limit <= 0) return const [];

    final query = _db.select(_db.cards).join([_courseOfCard()])
      ..addColumns([_lapses])
      ..where(_isNewCard(_db.cards) & _isInReview(subjectId, courseIds))
      ..orderBy([OrderingTerm.asc(_db.cards.id)])
      ..limit(limit);
    final rows = await query.get();
    return rows.map(_readCard).toList();
  }

  /// Number of new cards reviewed for the first time from [start] (included)
  /// to [end] (excluded): the bounds of today.
  ///
  /// Each new card creates exactly one row in `card_introductions`: its first
  /// answer. The next learning steps and the old reviews made with SM-2 do not
  /// count. A card deleted since then still counts, as in Anki.
  ///
  /// [end] matters if the phone's clock was once set ahead by mistake: without
  /// it, reviews dated in the future would count every day until that date.
  Future<int> countNewCardsReviewedBetween(DateTime start, DateTime end) async {
    final count = _introducedBetween(start.toUtc(), end.toUtc());
    final row = await _db.selectExpressions([count]).getSingle();
    return row.read(count) ?? 0;
  }

  /// Watches how many cards "Réviser tout" would offer right now:
  /// due cards + min(new cards, max(0, [newCardsPerDay] - new cards already
  /// introduced today)), excluding suspended cards.
  ///
  /// Uses a single Drift query with three typed subqueries so:
  /// - dates use Drift's typed ISO-8601 text expressions,
  /// - predicates match [getDueCards], [getNewCards], and
  ///   [countNewCardsReviewedBetween] exactly,
  /// - Drift watches `cards` and `card_introductions` and re-emits whenever either
  ///   table changes.
  Stream<int> watchReviewCount({
    required DateTime startOfToday,
    required DateTime endOfToday,
    required int newCardsPerDay,
  }) {
    final startUtc = startOfToday.toUtc();
    final endUtc = endOfToday.toUtc();

    final dueCount = subqueryExpression<int>(
      _db.selectOnly(_db.cards)
        ..addColumns([_db.cards.id.count()])
        ..where(_isDueCard(_db.cards, endUtc)),
    );
    final newCount = subqueryExpression<int>(
      _db.selectOnly(_db.cards)
        ..addColumns([_db.cards.id.count()])
        ..where(_isNewCard(_db.cards)),
    );
    final introducedToday = _introducedBetween(startUtc, endUtc);

    return _db
        .selectExpressions([dueCount, newCount, introducedToday])
        .watchSingle()
        .map((row) {
          final due = row.read(dueCount) ?? 0;
          final availableNew = row.read(newCount) ?? 0;
          final introduced = row.read(introducedToday) ?? 0;
          final remainingQuota = math.max(0, newCardsPerDay - introduced);
          return due + math.min(availableNew, remainingQuota);
        });
  }

  /// Watches what each course of [subjectId] and of the folders inside it has
  /// to review today, with the same conditions as [getDueCards], [getNewCards]
  /// and [countNewCardsReviewedBetween].
  Stream<SubjectReviewCounts> watchSubjectReviewCounts({
    required int subjectId,
    required DateTime startOfToday,
    required DateTime endOfToday,
  }) {
    final endUtc = endOfToday.toUtc();
    final courseId = _db.cards.courseId;
    final due = _db.cards.id.count(filter: _isDueCard(_db.cards, endUtc));
    final newCards = _db.cards.id.count(filter: _isNewCard(_db.cards));
    final introducedToday = _introducedBetween(startOfToday.toUtc(), endUtc);
    final query = _db.selectOnly(_db.cards).join([_courseOfCard()])
      ..addColumns([courseId, due, newCards, introducedToday])
      ..where(isInSubtree(_db, _db.courses.subjectId, subjectId))
      ..groupBy([courseId]);
    return query.watch().map(
      (rows) => SubjectReviewCounts(
        byCourse: {
          for (final row in rows)
            row.read(courseId)!: (
              due: row.read(due) ?? 0,
              newCards: row.read(newCards) ?? 0,
            ),
        },
        // No row means no card at all: the limit does not matter.
        newCardsIntroducedToday: rows.isEmpty
            ? 0
            : rows.first.read(introducedToday) ?? 0,
      ),
    );
  }

  /// One card. Throws a [StateError] if it does not exist.
  Future<Card> getCard(int id) {
    final query = _db.select(_db.cards)..where((c) => c.id.equals(id));
    return query.addColumns([_lapses]).getSingle().then(_readCard);
  }

  /// Changes the text, type and flag of one card. Its review state and its
  /// history stay the same.
  ///
  /// Throws a [StateError] if the card does not exist.
  Future<void> updateCardContent(int cardId, CardDraft content) async {
    final updatedRows =
        await (_db.update(_db.cards)..where((c) => c.id.equals(cardId))).write(
          CardsCompanion(
            type: Value(content.type),
            context: Value(content.context),
            front: Value(content.front),
            back: Value(content.back),
            flag: Value(content.flag),
          ),
        );
    if (updatedRows == 0) throw StateError('Card $cardId not found.');
  }

  /// Suspends or reactivates one card without changing its review state.
  Future<void> setSuspended(int cardId, bool suspended) async {
    await (_db.update(_db.cards)..where((c) => c.id.equals(cardId))).write(
      CardsCompanion(suspended: Value(suspended)),
    );
  }

  /// Deletes one card (and, via cascade, its review history) inside a single
  /// transaction, returning an opaque [DeletedCard] snapshot for Undo.
  Future<DeletedCard> deleteCard(int cardId) {
    return _db.transaction(() async {
      final cardRow = await (_db.select(
        _db.cards,
      )..where((c) => c.id.equals(cardId))).getSingle();
      final reviewRows =
          await (_db.select(_db.reviews)
                ..where((r) => r.cardId.equals(cardId))
                ..orderBy([(r) => OrderingTerm.asc(r.id)]))
              .get();
      await (_db.delete(_db.cards)..where((c) => c.id.equals(cardId))).go();
      return DeletedCard._(cardRow, List.unmodifiable(reviewRows));
    });
  }

  /// Restores a card previously returned by [deleteCard] inside a single
  /// transaction, keeping the exact same card id, columns, and review rows.
  ///
  /// Throws if the card's course was deleted meanwhile (foreign key constraint).
  Future<void> restoreCard(DeletedCard deleted) {
    return _db.transaction(() async {
      await _db.into(_db.cards).insert(deleted._card.toCompanion(false));
      if (deleted._reviews.isNotEmpty) {
        await _db.batch((batch) {
          batch.insertAll(_db.reviews, [
            for (final review in deleted._reviews) review.toCompanion(false),
          ]);
        });
      }
    });
  }

  /// Saves one review answer in a single Drift transaction: updates the card's
  /// review state and inserts a row into the `reviews` history.
  ///
  /// Both writes happen inside `_db.transaction` so either BOTH succeed or
  /// NEITHER is kept: if inserting the review row fails, SQLite rolls back the
  /// card update automatically and the database stays consistent.
  ///
  /// Returns the id of the history row, to be given to [undoReview].
  Future<int> saveReview({
    required Card card,
    required ReviewState newState,
    required ReviewGrade grade,
    required DateTime reviewedAt,
  }) {
    return _db.transaction(() async {
      await _writeReviewState(card.id, newState);
      final reviewId = await _db
          .into(_db.reviews)
          .insert(
            ReviewsCompanion.insert(
              cardId: card.id,
              reviewedAt: reviewedAt.toUtc(),
              grade: grade.quality,
              intervalBeforeDays: card.reviewState.intervalDays,
              intervalAfterDays: newState.intervalDays,
              phaseBefore: Value(card.reviewState.phase),
            ),
          );
      if (card.reviewState.phase == CardPhase.newCard) {
        await _db
            .into(_db.cardIntroductions)
            .insert(
              CardIntroductionsCompanion.insert(
                reviewId: Value(reviewId),
                introducedAt: reviewedAt.toUtc(),
              ),
            );
      }
      return reviewId;
    });
  }

  /// Cancels a review saved with [saveReview], in a single transaction: removes
  /// its history row and gives [cardBefore] back the state it had before.
  ///
  /// Throws a [StateError] (and changes nothing) if the review no longer
  /// exists, for example because its card was deleted.
  Future<void> undoReview({required int reviewId, required Card cardBefore}) {
    return _db.transaction(() async {
      final deletedRows = await (_db.delete(
        _db.reviews,
      )..where((r) => r.id.equals(reviewId))).go();
      if (deletedRows == 0) throw StateError('Review $reviewId not found.');
      await (_db.delete(
        _db.cardIntroductions,
      )..where((i) => i.reviewId.equals(reviewId))).go();
      await _writeReviewState(cardBefore.id, cardBefore.reviewState);
    });
  }

  Future<void> _writeReviewState(int cardId, ReviewState state) async {
    await (_db.update(_db.cards)..where((c) => c.id.equals(cardId))).write(
      CardsCompanion(
        phase: Value(state.phase),
        step: Value(state.step),
        scheduledDays: Value(state.intervalDays),
        stability: Value(state.memory?.stability),
        difficulty: Value(state.memory?.difficulty),
        lastReviewedAt: Value(state.lastReviewedAt?.toUtc()),
        dueAt: Value(state.dueAt.toUtc()),
      ),
    );
  }

  static Expression<bool> _isDueCard($CardsTable c, DateTime beforeUtc) {
    return c.suspended.equals(false) &
        c.phase.equalsValue(CardPhase.newCard).not() &
        c.dueAt.isSmallerThanValue(beforeUtc);
  }

  /// Filter of a review session. The query must be joined to the courses.
  Expression<bool> _isInReview(int? subjectId, List<int>? courseIds) {
    return Expression.and([
      if (subjectId != null) isInSubtree(_db, _db.courses.subjectId, subjectId),
      if (courseIds != null) _db.cards.courseId.isIn(courseIds),
    ], ifEmpty: const Constant(true));
  }

  static Expression<bool> _isNewCard($CardsTable c) {
    return c.suspended.equals(false) & c.phase.equalsValue(CardPhase.newCard);
  }

  /// See [countNewCardsReviewedBetween].
  Expression<int> _introducedBetween(DateTime startUtc, DateTime endUtc) {
    final introductions = _db.cardIntroductions;
    return subqueryExpression<int>(
      _db.selectOnly(introductions)
        ..addColumns([introductions.reviewId.count()])
        ..where(
          introductions.introducedAt.isBiggerOrEqualValue(startUtc) &
              introductions.introducedAt.isSmallerThanValue(endUtc),
        ),
    );
  }

  /// Number of lapses of each card of a query (see isLapse), in the same query:
  /// SQLite finds the reviews of a card with their index, and the Streams also
  /// follow the reviews.
  ///
  /// The reviews made with SM-2 (`phaseBefore` null) do not count: the progress
  /// started again from zero with FSRS.
  late final Expression<int> _lapses = subqueryExpression<int>(
    _db.selectOnly(_db.reviews)
      ..addColumns([_db.reviews.id.count()])
      ..where(
        _db.reviews.cardId.equalsExp(_db.cards.id) &
            _db.reviews.phaseBefore.equalsValue(CardPhase.review) &
            _db.reviews.grade.equals(ReviewGrade.again.quality),
      ),
  );

  /// The card of one row. The query must have the [_lapses] column.
  Card _readCard(TypedResult result) {
    final row = result.readTable(_db.cards);
    final stability = row.stability;
    final difficulty = row.difficulty;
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
        phase: row.phase,
        step: row.step,
        intervalDays: row.scheduledDays,
        memory: stability == null || difficulty == null
            ? null
            : MemoryState(stability: stability, difficulty: difficulty),
        lastReviewedAt: row.lastReviewedAt,
        dueAt: row.dueAt,
      ),
      lapses: result.read(_lapses) ?? 0,
    );
  }
}

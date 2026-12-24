import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/ui/browse/browse_view_model.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

class _FailingCardRepository extends CardRepository {
  _FailingCardRepository(super.db);

  /// When set, replaces the Stream of the database.
  Stream<List<Card>>? cardsStream;

  @override
  Stream<List<Card>> watchCardsOfCourse(int courseId) =>
      cardsStream ?? super.watchCardsOfCourse(courseId);

  bool failSuspend = false;
  bool failDelete = false;
  bool failRestore = false;

  @override
  Future<void> setSuspended(int cardId, bool suspended) async {
    if (failSuspend) throw Exception('Simulated suspend error');
    return super.setSuspended(cardId, suspended);
  }

  @override
  Future<DeletedCard> deleteCard(int cardId) async {
    if (failDelete) throw Exception('Simulated delete error');
    return super.deleteCard(cardId);
  }

  @override
  Future<void> restoreCard(DeletedCard deleted) async {
    if (failRestore) throw Exception('Simulated restore error');
    return super.restoreCard(deleted);
  }
}

void main() {
  late AppDatabase db;
  late SubjectRepository subjects;
  late CourseRepository courses;
  late CardRepository cards;
  late int algebra;
  late int groupsCourse;
  late int ringsCourse;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    cards = CardRepository(db);

    algebra = await subjects.addSubject('Algèbre');
    final analysis = await subjects.addSubject('Analyse');

    // Insert "Groupes" before "Anneaux" so alphabetical order differs from id.
    groupsCourse = await courses.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    ringsCourse = await courses.addCourse(
      subjectId: algebra,
      title: 'Anneaux',
      content: '',
    );
    final sequencesCourse = await courses.addCourse(
      subjectId: analysis,
      title: 'Suites',
      content: '',
    );

    await cards.addCards(groupsCourse, const [
      CardDraft(type: CardType.memorize, context: 'G', front: 'G1', back: 'B1'),
      CardDraft(type: CardType.memorize, context: 'G', front: 'G2', back: 'B2'),
      CardDraft(type: CardType.memorize, context: 'G', front: 'G3', back: 'B3'),
    ]);
    await cards.addCards(ringsCourse, const [
      CardDraft(type: CardType.memorize, context: 'A', front: 'A1', back: 'B4'),
      CardDraft(
        type: CardType.understand,
        context: 'A',
        front: 'A2',
        back: 'B5',
      ),
    ]);
    await cards.addCards(sequencesCourse, const [
      CardDraft(type: CardType.memorize, context: 'S', front: 'S1', back: 'B6'),
    ]);
  });

  tearDown(() async {
    await db.close();
  });

  test('subject mode loads cards ordered by course title then card id, '
      'including suspended cards', () async {
    // Suspend one card to verify Browse mode still includes it.
    final ringsCards = await cards.watchCardsOfCourse(ringsCourse).first;
    await (db.update(db.cards)..where((c) => c.id.equals(ringsCards.first.id)))
        .write(const CardsCompanion(suspended: Value(true)));

    final viewModel = BrowseViewModel.subject(algebra, cards, subjects);
    expect(viewModel.isLoading, isTrue);

    await changeUntil(
      viewModel,
      () => !viewModel.isLoading && viewModel.title != null,
    );

    expect(viewModel.hasError, isFalse);
    expect(viewModel.title, 'Algèbre');
    expect(viewModel.cards.map((c) => c.front), ['A1', 'A2', 'G1', 'G2', 'G3']);
    expect(viewModel.cards.first.suspended, isTrue);
    viewModel.dispose();
  });

  test('course mode loads only that course cards in id order', () async {
    final viewModel = BrowseViewModel.course(groupsCourse, cards, courses);
    await changeUntil(
      viewModel,
      () => !viewModel.isLoading && viewModel.title != null,
    );

    expect(viewModel.hasError, isFalse);
    expect(viewModel.title, 'Groupes');
    expect(viewModel.cards.map((c) => c.front), ['G1', 'G2', 'G3']);
    viewModel.dispose();
  });

  test('toggleShuffle produces a different permutation of the same cards and '
      'toggling back restores the original order', () async {
    final viewModel = BrowseViewModel.subject(
      algebra,
      cards,
      subjects,
      random: Random(42),
    );
    await changeUntil(viewModel, () => !viewModel.isLoading);

    final originalOrder = viewModel.cards.map((c) => c.id).toList();
    expect(viewModel.isShuffled, isFalse);

    viewModel.toggleShuffle();
    final shuffledOrder = viewModel.cards.map((c) => c.id).toList();
    expect(viewModel.isShuffled, isTrue);
    expect(shuffledOrder, isNot(equals(originalOrder)));
    expect(shuffledOrder, unorderedEquals(originalOrder));

    viewModel.toggleShuffle();
    expect(viewModel.isShuffled, isFalse);
    expect(viewModel.cards.map((c) => c.id).toList(), equals(originalOrder));
    viewModel.dispose();
  });

  test('browsing never changes card review states in the database', () async {
    final beforeRows = await db.select(db.cards).get();
    final beforeReviews = await db.select(db.reviews).get();

    final viewModel = BrowseViewModel.subject(
      algebra,
      cards,
      subjects,
      random: Random(7),
    );
    await changeUntil(
      viewModel,
      () => !viewModel.isLoading && viewModel.title != null,
    );
    viewModel.toggleShuffle();
    viewModel.toggleShuffle();
    viewModel.dispose();

    final afterRows = await db.select(db.cards).get();
    final afterReviews = await db.select(db.reviews).get();

    expect(afterReviews, equals(beforeReviews));
    expect(afterRows, hasLength(beforeRows.length));
    for (var i = 0; i < beforeRows.length; i++) {
      expect(afterRows[i].repetitions, beforeRows[i].repetitions);
      expect(afterRows[i].intervalDays, beforeRows[i].intervalDays);
      expect(afterRows[i].easeFactor, beforeRows[i].easeFactor);
      expect(afterRows[i].dueAt, beforeRows[i].dueAt);
      expect(afterRows[i].suspended, beforeRows[i].suspended);
    }
  });

  test('unknown subject or early dispose causes no error', () async {
    final unknown = BrowseViewModel.subject(999, cards, subjects);
    await changeUntil(unknown, () => !unknown.isLoading);
    await pumpEventQueue();
    expect(unknown.cards, isEmpty);
    expect(unknown.title, isNull);
    unknown.dispose();

    final early = BrowseViewModel.course(groupsCourse, cards, courses);
    early.dispose();
    await pumpEventQueue();
  });

  test(
    'shuffled mode keeps card order on suspend, drops deleted cards '
    'in place, and appends newly added or restored cards at the end',
    () async {
      final viewModel = BrowseViewModel.subject(
        algebra,
        cards,
        subjects,
        random: Random(42),
      );
      await changeUntil(viewModel, () => !viewModel.isLoading);

      viewModel.toggleShuffle();
      final shuffledIds = viewModel.cards.map((c) => c.id).toList();
      final target = viewModel.cards[2];

      // Suspending updates the card in place without reshuffling.
      expect(await viewModel.setSuspended(target, true), isNull);
      await changeUntil(viewModel, () => viewModel.cards[2].suspended);
      expect(viewModel.cards.map((c) => c.id).toList(), equals(shuffledIds));
      expect(viewModel.cards[2].id, target.id);
      expect(viewModel.cards[2].suspended, isTrue);

      // Deleting drops only the removed card without reordering the rest.
      final deleteResult = await viewModel.deleteCard(target);
      expect(deleteResult.error, isNull);
      final deleted = deleteResult.deleted!;
      await changeUntil(viewModel, () => viewModel.cards.length == 4);
      expect(
        viewModel.cards.map((c) => c.id).toList(),
        equals([
          for (final id in shuffledIds)
            if (id != target.id) id,
        ]),
      );

      // Restoring appends the unknown card at the end of the shuffled order.
      expect(await viewModel.restoreCard(deleted), isNull);
      await changeUntil(viewModel, () => viewModel.cards.length == 5);
      expect(
        viewModel.cards.map((c) => c.id).toList(),
        equals([
          for (final id in shuffledIds)
            if (id != target.id) id,
          target.id,
        ]),
      );

      // Adding a brand new card also appends it at the end.
      await cards.addCards(groupsCourse, const [
        CardDraft(
          type: CardType.memorize,
          context: 'G',
          front: 'G4',
          back: 'B7',
        ),
      ]);
      await changeUntil(viewModel, () => viewModel.cards.length == 6);
      expect(viewModel.cards.last.front, 'G4');

      viewModel.dispose();
    },
  );

  test(
    'restoreCard still restores in database after ViewModel is disposed',
    () async {
      final viewModel = BrowseViewModel.course(groupsCourse, cards, courses);
      await changeUntil(viewModel, () => !viewModel.isLoading);
      final target = viewModel.cards.first;

      final deleteResult = await viewModel.deleteCard(target);
      expect(deleteResult.error, isNull);
      final deleted = deleteResult.deleted!;

      // Close the screen (dispose the ViewModel), then undo.
      viewModel.dispose();
      expect(await viewModel.restoreCard(deleted), isNull);

      final after = await cards.watchCardsOfCourse(groupsCourse).first;
      expect(after.any((c) => c.id == target.id), isTrue);
    },
  );

  test(
    'returns French error messages when suspend, delete or restore fails',
    () async {
      final failingRepo = _FailingCardRepository(db);
      final viewModel = BrowseViewModel.course(
        groupsCourse,
        failingRepo,
        courses,
      );
      await changeUntil(viewModel, () => !viewModel.isLoading);
      final target = viewModel.cards.first;

      failingRepo.failSuspend = true;
      expect(
        await viewModel.setSuspended(target, true),
        'Impossible de suspendre la fiche.',
      );
      expect(
        await viewModel.setSuspended(target, false),
        'Impossible de réactiver la fiche.',
      );
      failingRepo.failSuspend = false;

      failingRepo.failDelete = true;
      final failedDelete = await viewModel.deleteCard(target);
      expect(failedDelete.deleted, isNull);
      expect(failedDelete.error, 'Impossible de supprimer la fiche.');
      failingRepo.failDelete = false;

      // Delete succeeds, then delete parent course so restore fails in SQLite.
      final okDelete = await viewModel.deleteCard(target);
      expect(okDelete.deleted, isNotNull);
      await courses.deleteCourse(groupsCourse);
      expect(
        await viewModel.restoreCard(okDelete.deleted!),
        'Impossible de restaurer la fiche.',
      );

      viewModel.dispose();
    },
  );

  test('a reading failure ends the loading and sets hasError', () async {
    final failingRepo = _FailingCardRepository(db)
      ..cardsStream = Stream.error(Exception('Simulated read error'));
    final viewModel = BrowseViewModel.course(
      groupsCourse,
      failingRepo,
      courses,
    );

    await changeUntil(viewModel, () => viewModel.hasError);

    expect(viewModel.isLoading, isFalse);
    viewModel.dispose();
  });
}

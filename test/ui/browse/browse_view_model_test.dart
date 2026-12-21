import 'dart:math';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/ui/browse/browse_view_model.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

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
}

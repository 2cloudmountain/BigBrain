import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';

void main() {
  late AppDatabase db;
  late CardRepository repository;
  late int courseId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = CardRepository(db);
    // Cards need an existing course. We insert it directly with Drift so
    // these tests do not depend on CourseRepository.
    final subjectId = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'Algèbre'));
    courseId = await db
        .into(db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: subjectId,
            title: 'Groupes',
            content: '# Groupes',
            createdAt: DateTime.utc(2026, 11, 28),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  const drafts = [
    CardDraft(
      type: CardType.memorize,
      context: 'Groupes – morphismes',
      front: 'Recto 1',
      back: 'Verso 1',
    ),
    CardDraft(
      type: CardType.understand,
      context: 'Groupes – noyau',
      front: 'Recto 2',
      back: 'Verso 2',
      flag: CardFlag.extra,
    ),
  ];

  test(
    'addCards saves the drafts, in order, with a new review state',
    () async {
      final before = DateTime.now().toUtc();
      await repository.addCards(courseId, drafts);

      final cards = await repository.watchCardsOfCourse(courseId).first;

      expect(cards.map((c) => c.front), ['Recto 1', 'Recto 2']);
      expect(cards[1].type, CardType.understand);
      expect(cards[1].flag, CardFlag.extra);
      expect(cards[1].context, 'Groupes – noyau');
      expect(cards[0].flag, CardFlag.none);
      expect(cards[0].suspended, isFalse);

      final state = cards[0].reviewState;
      expect(state.repetitions, 0);
      expect(state.intervalDays, 0);
      expect(state.easeFactor, 2.5);
      // Due right away, stored in UTC.
      expect(state.dueAt.isUtc, isTrue);
      expect(state.dueAt.isBefore(before), isFalse);
    },
  );

  test('watchCardsOfCourse only returns the cards of that course', () async {
    final otherCourse = await db
        .into(db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: 1,
            title: 'Anneaux',
            content: '# Anneaux',
            createdAt: DateTime.utc(2026, 11, 28),
          ),
        );
    await repository.addCards(courseId, drafts);
    await repository.addCards(otherCourse, [drafts.first]);

    final cards = await repository.watchCardsOfCourse(otherCourse).first;

    expect(cards, hasLength(1));
    expect(cards.single.courseId, otherCourse);
  });

  test(
    'watchCardsOfSubject returns cards of all courses of that subject, '
    'sorted by course title then card id, including suspended cards',
    () async {
      // setUp already created subject 1 ("Algèbre") with course "Groupes".
      // Add "Anneaux" AFTER "Groupes" so its course id is bigger, while its
      // title comes first alphabetically.
      final ringsCourse = await db
          .into(db.courses)
          .insert(
            CoursesCompanion.insert(
              subjectId: 1,
              title: 'Anneaux',
              content: '# Anneaux',
              createdAt: DateTime.utc(2026, 11, 28),
            ),
          );
      final otherSubject = await db
          .into(db.subjects)
          .insert(SubjectsCompanion.insert(name: 'Analyse'));
      final otherSubjectCourse = await db
          .into(db.courses)
          .insert(
            CoursesCompanion.insert(
              subjectId: otherSubject,
              title: 'Suites',
              content: '# Suites',
              createdAt: DateTime.utc(2026, 11, 28),
            ),
          );

      await repository.addCards(courseId, [
        const CardDraft(
          type: CardType.memorize,
          context: 'Groupes',
          front: 'G1',
          back: 'BG1',
        ),
        const CardDraft(
          type: CardType.memorize,
          context: 'Groupes',
          front: 'G2',
          back: 'BG2',
        ),
      ]);
      await repository.addCards(ringsCourse, [
        const CardDraft(
          type: CardType.memorize,
          context: 'Anneaux',
          front: 'A1',
          back: 'BA1',
        ),
        const CardDraft(
          type: CardType.understand,
          context: 'Anneaux',
          front: 'A2',
          back: 'BA2',
        ),
      ]);
      // Mark one card as suspended: Browse mode must still receive it.
      final ringsCards = await repository.watchCardsOfCourse(ringsCourse).first;
      await (db.update(db.cards)..where((c) => c.id.equals(ringsCards[1].id)))
          .write(const CardsCompanion(suspended: Value(true)));

      await repository.addCards(otherSubjectCourse, [
        const CardDraft(
          type: CardType.memorize,
          context: 'Suites',
          front: 'S1',
          back: 'BS1',
        ),
      ]);

      final cards = await repository.watchCardsOfSubject(1).first;

      expect(cards.map((c) => c.front), ['A1', 'A2', 'G1', 'G2']);
      expect(cards[1].suspended, isTrue);
    },
  );

  test('watchCardsOfSubject emits a new list when a card is added', () async {
    final check = expectLater(
      repository.watchCardsOfSubject(1).map((list) => list.length),
      emitsInOrder([0, 2]),
    );
    await repository.addCards(courseId, drafts);
    await check;
  });
}

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';

void main() {
  // late: the variable is filled in setUp, before each test.
  late AppDatabase db;

  setUp(() {
    // A fresh, empty database in RAM for each test.
    db = AppDatabase(NativeDatabase.memory());
  });

  tearDown(() async {
    await db.close();
  });

  // Small helpers so each test only shows what it checks.
  Future<int> addSubject(String name) =>
      db.into(db.subjects).insert(SubjectsCompanion.insert(name: name));

  Future<int> addCourse(int subjectId, String title) => db
      .into(db.courses)
      .insert(
        CoursesCompanion.insert(
          subjectId: subjectId,
          title: title,
          content: '# $title',
          createdAt: DateTime.utc(2026, 11, 28, 9, 30),
        ),
      );

  Future<int> addCard(int courseId) => db
      .into(db.cards)
      .insert(
        CardsCompanion.insert(
          courseId: courseId,
          type: CardType.memorize,
          context: 'Suites – convergence',
          front: r'Définition de $u_n \to \ell$ ?',
          back: r'$\forall \varepsilon > 0, \exists N, ...$',
          dueAt: DateTime.utc(2026, 11, 28),
        ),
      );

  test('inserts and reads a course with its fields', () async {
    final subjectId = await addSubject('Analyse');
    final courseId = await addCourse(subjectId, 'Suites');

    final course = await (db.select(
      db.courses,
    )..where((c) => c.id.equals(courseId))).getSingle();

    expect(course.subjectId, subjectId);
    expect(course.title, 'Suites');
    expect(course.content, '# Suites');
    // Same moment and still in UTC after the round trip through the database.
    expect(course.createdAt, DateTime.utc(2026, 11, 28, 9, 30));
    expect(course.createdAt.isUtc, isTrue);
  });

  test('a new card gets the default review state', () async {
    final courseId = await addCourse(await addSubject('Analyse'), 'Suites');
    final cardId = await addCard(courseId);

    final card = await (db.select(
      db.cards,
    )..where((c) => c.id.equals(cardId))).getSingle();

    expect(card.type, CardType.memorize);
    expect(card.flag, CardFlag.none);
    expect(card.suspended, isFalse);
    expect(card.repetitions, 0);
    expect(card.intervalDays, 0);
    expect(card.easeFactor, 2.5);
  });

  test(
    'watchCoursesOfSubject lists only that subject, sorted by title',
    () async {
      final analysis = await addSubject('Analyse');
      final algebra = await addSubject('Algèbre');
      await addCourse(analysis, 'Suites');
      await addCourse(analysis, 'Limites');
      await addCourse(algebra, 'Groupes');

      final courses = await db.watchCoursesOfSubject(analysis).first;

      expect(courses.map((c) => c.title), ['Limites', 'Suites']);
    },
  );

  test('watchCoursesOfSubject emits again when a course is added', () async {
    final analysis = await addSubject('Analyse');

    // expectLater checks the successive lists sent by the Stream.
    final check = expectLater(
      db.watchCoursesOfSubject(analysis).map((list) => list.length),
      emitsInOrder([0, 1]),
    );
    await addCourse(analysis, 'Suites');
    await check;
  });

  test('deleting a subject deletes its courses, cards and reviews', () async {
    final analysis = await addSubject('Analyse');
    final algebra = await addSubject('Algèbre');
    final courseId = await addCourse(analysis, 'Suites');
    final cardId = await addCard(courseId);
    await db
        .into(db.reviews)
        .insert(
          ReviewsCompanion.insert(
            cardId: cardId,
            reviewedAt: DateTime.utc(2026, 11, 28),
            grade: 4,
            intervalBeforeDays: 0,
            intervalAfterDays: 1,
          ),
        );
    await addCourse(algebra, 'Groupes');

    await (db.delete(db.subjects)..where((s) => s.id.equals(analysis))).go();

    final courses = await db.select(db.courses).get();
    expect(courses.map((c) => c.title), ['Groupes']);
    expect(await db.select(db.cards).get(), isEmpty);
    expect(await db.select(db.reviews).get(), isEmpty);
  });

  test('two subjects cannot have the same name', () async {
    await addSubject('Analyse');
    expect(addSubject('Analyse'), throwsA(isA<SqliteException>()));
  });

  test('a course cannot point to a subject that does not exist', () async {
    // Foreign keys are on: SQLite refuses the insertion.
    expect(addCourse(999, 'Orphelin'), throwsA(isA<SqliteException>()));
  });
}

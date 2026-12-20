import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/sample_data_seeder.dart';
import 'package:big_brain/data/services/database/app_database.dart';

import 'package:big_brain/domain/models/card_draft.dart';

/// A CardRepository whose addCards always fails, to simulate a problem in
/// the middle of the sample data.
class FailingCardRepository extends CardRepository {
  FailingCardRepository(super.db);

  @override
  Future<void> addCards(int courseId, List<CardDraft> drafts) {
    throw StateError('simulated failure');
  }
}

void main() {
  late AppDatabase db;
  late SampleDataSeeder seeder;

  final courseMarkdown = File('assets/examples/course.md').readAsStringSync();
  final cardsJson = File('assets/examples/cards.json').readAsStringSync();

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    seeder = SampleDataSeeder(
      database: db,
      subjects: SubjectRepository(db),
      courses: CourseRepository(db),
      cards: CardRepository(db),
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('fills an empty database with the sample files', () async {
    final seeded = await seeder.seedIfEmpty(
      courseMarkdown: courseMarkdown,
      cardsJson: cardsJson,
    );

    expect(seeded, isTrue);
    final subjects = await db.select(db.subjects).get();
    expect(subjects.single.name, SampleDataSeeder.subjectName);
    final courses = await db.select(db.courses).get();
    expect(courses.single.content, courseMarkdown);
    expect(
      await db.select(db.cards).get(),
      hasLength(greaterThanOrEqualTo(10)),
    );
  });

  test('adds the LaTeX test course when it is given', () async {
    await seeder.seedIfEmpty(
      courseMarkdown: courseMarkdown,
      cardsJson: cardsJson,
      latexMarkdown: r'$x$',
    );

    final courses = await db.select(db.courses).get();
    expect(courses.map((c) => c.title), [
      SampleDataSeeder.courseTitle,
      SampleDataSeeder.latexCourseTitle,
    ]);
    expect(courses.last.content, r'$x$');
  });

  test('does nothing when a subject already exists', () async {
    await SubjectRepository(db).addSubject('Analyse');

    final seeded = await seeder.seedIfEmpty(
      courseMarkdown: courseMarkdown,
      cardsJson: cardsJson,
    );

    expect(seeded, isFalse);
    expect(await db.select(db.courses).get(), isEmpty);
  });

  test('invalid JSON: nothing is inserted', () async {
    await expectLater(
      seeder.seedIfEmpty(courseMarkdown: courseMarkdown, cardsJson: '{'),
      throwsFormatException,
    );
    expect(await db.select(db.subjects).get(), isEmpty);
  });

  test('a failure in the middle: nothing is kept (transaction)', () async {
    final failingSeeder = SampleDataSeeder(
      database: db,
      subjects: SubjectRepository(db),
      courses: CourseRepository(db),
      cards: FailingCardRepository(db),
    );

    await expectLater(
      failingSeeder.seedIfEmpty(
        courseMarkdown: courseMarkdown,
        cardsJson: cardsJson,
      ),
      throwsStateError,
    );
    // The subject and the course, inserted before the failure, are undone.
    expect(await db.select(db.subjects).get(), isEmpty);
    expect(await db.select(db.courses).get(), isEmpty);
  });
}

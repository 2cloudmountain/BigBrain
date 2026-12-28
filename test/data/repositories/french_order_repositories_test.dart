import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

/// The order of the lists shown on the screens (see french_order.dart).
void main() {
  late AppDatabase db;
  late SubjectRepository subjects;
  late CourseRepository courses;
  late CardRepository cards;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    cards = CardRepository(db);
  });
  tearDown(() => db.close());

  /// Adds a course with one card, whose front is the title of the course.
  Future<void> addCourse(int subjectId, String title) async {
    final id = await courses.addCourse(
      subjectId: subjectId,
      title: title,
      content: '',
    );
    await cards.addCards(id, [
      CardDraft(type: CardType.memorize, context: '', front: title, back: ''),
    ]);
  }

  test('subjects: accents and capitals do not count', () async {
    for (final name in ['Topologie', 'analyse', 'Électronique']) {
      await subjects.addSubject(name);
    }
    final list = (await subjects.watchTree().first).childrenOf(null);
    expect(list.map((s) => s.name), ['analyse', 'Électronique', 'Topologie']);
  });

  test('courses and browsed cards: chapter 2 before chapter 10', () async {
    final subject = await subjects.addSubject('Algèbre');
    for (final title in ['Chapitre 10', 'Chapitre 2', 'Chapitre 1']) {
      await addCourse(subject, title);
    }
    const expected = ['Chapitre 1', 'Chapitre 2', 'Chapitre 10'];

    final ofSubject = await courses.watchCoursesOfSubject(subject).first;
    expect(ofSubject.map((c) => c.title), expected);
    final all = await courses.watchAllCourses().first;
    expect(all.map((c) => c.title), expected);
    final browsed = await cards.watchCardsOfSubject(subject).first;
    expect(browsed.map((c) => c.front), expected);
  });

  test('new cards are introduced in the order they were added', () async {
    final subject = await subjects.addSubject('Algèbre');
    for (final title in ['Chapitre 1', 'Chapitre 2', 'Chapitre 10']) {
      await addCourse(subject, title);
    }
    final all = await cards.getNewCards(limit: 2);
    expect(all.map((c) => c.front), ['Chapitre 1', 'Chapitre 2']);
    final filtered = await cards.getNewCards(subjectId: subject, limit: 2);
    expect(filtered.map((c) => c.front), ['Chapitre 1', 'Chapitre 2']);
  });
}

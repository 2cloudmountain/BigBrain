import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/ui/review/course_selection_view_model.dart';
import 'package:big_brain/ui/review/review_session_view_model.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

void main() {
  late AppDatabase db;
  late CardRepository cards;
  late CourseRepository courses;
  late SettingsRepository settings;
  late int subject;
  late int groups;
  late int rings;
  var now = DateTime(2026, 12, 27, 10);

  Future<int> addCourse(String title, int count) async {
    final id = await courses.addCourse(
      subjectId: subject,
      title: title,
      content: '',
    );
    await cards.addCards(id, [
      for (var i = 0; i < count; i++)
        CardDraft(
          type: CardType.memorize,
          context: '',
          front: '$title $i',
          back: '',
        ),
    ]);
    return id;
  }

  setUp(() async {
    now = DateTime(2026, 12, 27, 10);
    db = AppDatabase(NativeDatabase.memory());
    cards = CardRepository(db);
    courses = CourseRepository(db);
    settings = SettingsRepository(db);
    subject = await SubjectRepository(db).addSubject('Algèbre');
    groups = await addCourse('Groupes', 3);
    rings = await addCourse('Anneaux', 3);
    await addCourse('Corps', 0);
    await settings.setNewCardsPerDay(4);
  });

  tearDown(() => db.close());

  Future<CourseSelectionViewModel> openSelection() async {
    final viewModel = CourseSelectionViewModel(
      subject,
      courses,
      cards,
      settings,
      SubjectRepository(db),
      clock: () => now,
    );
    addTearDown(viewModel.dispose);
    expect(viewModel.isLoading, isTrue);
    expect(viewModel.sessionSize, 0);
    await changeUntil(viewModel, () => !viewModel.isLoading);
    return viewModel;
  }

  Future<ReviewSessionViewModel> openSession(List<int> ids) async {
    final session = ReviewSessionViewModel(
      cards,
      const FsrsScheduler(),
      settings,
      subjectId: subject,
      courseIds: ids,
      clock: () => now,
    );
    addTearDown(session.dispose);
    await changeUntil(
      session,
      () => session.state != ReviewSessionState.loading,
    );
    return session;
  }

  test('the announced size is the one of the session, before and after '
      'answers and an undo', () async {
    final selection = await openSelection();
    expect(selection.sessionSize, 0);
    selection
      ..setSelected(groups, true)
      ..setSelected(rings, true);
    expect(selection.selectedCourseIds, [rings, groups]);
    expect(selection.sessionSize, 4);

    final session = await openSession(selection.selectedCourseIds);
    expect(session.remaining, 4);

    session.showAnswer();
    await session.answer(ReviewGrade.easy);
    await changeUntil(selection, () => selection.sessionSize == 3);
    expect((await openSession([groups, rings])).remaining, 3);

    expect(await session.undoLastAnswer(), isNull);
    expect(session.remaining, 4);
    expect({groups, rings}, contains(session.currentCard!.courseId));
    await changeUntil(selection, () => selection.sessionSize == 4);

    // A card in its learning steps is no longer new, but still in the session.
    final course = session.currentCard!.courseId;
    await session.answer(ReviewGrade.good);
    await changeUntil(selection, () => selection.countsOf(course).due == 1);
    expect(selection.countsOf(course), (due: 1, newCards: 2));
    expect(selection.sessionSize, 4);
    expect(session.remaining, 4);
    expect((await openSession([groups, rings])).remaining, 4);
  });

  test('a deleted course is no longer chosen', () async {
    final selection = await openSelection();
    selection
      ..setSelected(groups, true)
      ..setSelected(rings, true);
    await courses.deleteCourse(groups);
    await changeUntil(selection, () => !selection.isSelected(groups));
    expect(selection.selectedCourseIds, [rings]);
    await changeUntil(selection, () => selection.sessionSize == 3);
  });

  test('explains when only the daily limit empties the session', () async {
    await settings.setNewCardsPerDay(1);
    final selection = await openSelection();
    selection.setSelected(groups, true);
    expect(selection.isNewCardLimitReached, isFalse);

    final session = await openSession([groups]);
    expect(session.isNewCardLimitReached, isFalse);
    session.showAnswer();
    await session.answer(ReviewGrade.good);

    // The limit is reached, but a card is waiting for its next step.
    await changeUntil(selection, () => selection.sessionSize == 1);
    final waiting = await openSession([groups]);
    expect(waiting.state, ReviewSessionState.question);
    expect(waiting.isNewCardLimitReached, isFalse);

    session.showAnswer();
    await session.answer(ReviewGrade.good);
    expect(session.state, ReviewSessionState.finished);

    await changeUntil(selection, () => selection.sessionSize == 0);
    expect(selection.isNewCardLimitReached, isTrue);
    expect(selection.sessionSize, 0);
    final blocked = await openSession([rings]);
    expect(blocked.state, ReviewSessionState.empty);
    expect(blocked.isNewCardLimitReached, isTrue);

    // A course without cards is just empty.
    final empty = await openSession([999]);
    expect(empty.state, ReviewSessionState.empty);
    expect(empty.isNewCardLimitReached, isFalse);

    // Until 4 in the morning, it is still the same day.
    now = DateTime(2026, 12, 28, 3, 59);
    selection.refreshIfDayChanged();
    expect((await openSession([rings])).isNewCardLimitReached, isTrue);
    now = DateTime(2026, 12, 28, 4);
    selection.refreshIfDayChanged();
    await changeUntil(selection, () => selection.sessionSize == 1);
    expect((await openSession([rings])).remaining, 1);

    // Two days later: the reviewed card is due and one new card is allowed.
    now = DateTime(2026, 12, 29, 10);
    selection.refreshIfDayChanged();
    await changeUntil(selection, () => selection.sessionSize == 2);
    expect(selection.isNewCardLimitReached, isFalse);
    expect((await openSession([groups])).remaining, 2);
  });
}

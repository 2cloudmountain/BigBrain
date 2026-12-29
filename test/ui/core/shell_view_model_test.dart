import 'dart:async';

import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/ui/core/shell_view_model.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

class _FailingReviewCountRepository extends CardRepository {
  _FailingReviewCountRepository(super.db);

  StreamController<int> controller = StreamController<int>();

  /// Daily limit received by the last call.
  int? receivedLimit;

  @override
  Stream<int> watchReviewCount({
    required DateTime startOfToday,
    required DateTime endOfToday,
    required int newCardsPerDay,
  }) {
    receivedLimit = newCardsPerDay;
    return controller.stream;
  }
}

/// The count is asked for once the daily limit has been read.
Future<void> _waitForLimit(_FailingReviewCountRepository repo) async {
  while (repo.receivedLimit == null) {
    await pumpEventQueue();
  }
}

void main() {
  late AppDatabase db;
  late SubjectRepository subjects;
  late CourseRepository courses;
  late CardRepository cards;
  late SettingsRepository settings;
  late int courseId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    cards = CardRepository(db);
    settings = SettingsRepository(db);

    final subjectId = await subjects.addSubject('Algèbre');
    courseId = await courses.addCourse(
      subjectId: subjectId,
      title: 'Groupes',
      content: '',
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('tracks live review count, drops after answer, and refreshes on a new '
      'day', () async {
    var now = DateTime(2026, 12, 21, 10, 0);
    await cards.addCards(courseId, const [
      CardDraft(type: CardType.memorize, context: 'G', front: 'Q1', back: 'A1'),
      CardDraft(type: CardType.memorize, context: 'G', front: 'Q2', back: 'A2'),
    ]);

    final vm = ShellViewModel(cards, settings, clock: () => now);
    await changeUntil(vm, () => vm.reviewCount == 2);

    // Answering Q1 (due tomorrow) lowers the badge count to 1.
    final loaded = await cards.watchCardsOfCourse(courseId).first;
    await cards.saveReview(
      card: loaded.first,
      newState: ReviewState(
        phase: CardPhase.review,
        intervalDays: 1,
        memory: const MemoryState(stability: 1, difficulty: 5),
        dueAt: DateTime(2026, 12, 22, 10, 0).toUtc(),
      ),
      grade: ReviewGrade.good,
      reviewedAt: now.toUtc(),
    );
    await changeUntil(vm, () => vm.reviewCount == 1);

    // Same day: refreshIfDayChanged is a no-op.
    now = DateTime(2026, 12, 21, 22, 0);
    vm.refreshIfDayChanged();
    await pumpEventQueue();
    expect(vm.reviewCount, 1);

    // Next day: Q1 becomes due again -> count goes back to 2 after refresh.
    now = DateTime(2026, 12, 22, 8, 0);
    vm.refreshIfDayChanged();
    await changeUntil(vm, () => vm.reviewCount == 2);

    vm.dispose();
  });

  test(
    'hides badge without crashing when watchReviewCount emits an error',
    () async {
      final repo = _FailingReviewCountRepository(db);
      final vm = ShellViewModel(repo, settings);

      repo.controller.add(4);
      await changeUntil(vm, () => vm.reviewCount == 4);

      repo.controller.addError(Exception('DB failure'));
      await changeUntil(vm, () => vm.reviewCount == 0);

      vm.dispose();
      await repo.controller.close();
    },
  );

  test('an answer given after 4 in the morning moves the badge to the new '
      'day', () async {
    var now = DateTime(2026, 12, 21, 3, 50);
    await cards.addCards(courseId, const [
      CardDraft(type: CardType.memorize, context: '', front: 'Q1', back: 'A1'),
      CardDraft(type: CardType.memorize, context: '', front: 'Q2', back: 'A2'),
    ]);
    final loaded = await cards.watchCardsOfCourse(courseId).first;
    Future<void> answer(int index, {required DateTime dueAt}) =>
        cards.saveReview(
          card: loaded[index],
          newState: ReviewState(
            phase: CardPhase.review,
            intervalDays: 1,
            memory: const MemoryState(stability: 1, difficulty: 5),
            dueAt: dueAt.toUtc(),
          ),
          grade: ReviewGrade.good,
          reviewedAt: now.toUtc(),
        );
    // Due at 10 in the morning: in the review day that starts at 4.
    await answer(0, dueAt: DateTime(2026, 12, 21, 10));
    final vm = ShellViewModel(cards, settings, clock: () => now);
    await changeUntil(vm, () => vm.reviewCount == 1);

    // The session goes past 4, and the app never leaves the screen.
    now = DateTime(2026, 12, 21, 4, 10);
    await answer(1, dueAt: DateTime(2026, 12, 22, 4, 10));
    await pumpEventQueue();
    expect(vm.reviewCount, 1, reason: 'the first card is due now');
    vm.dispose();
  });

  test('uses the daily limit of the settings, and follows it', () async {
    await cards.addCards(courseId, [
      for (var i = 0; i < 5; i++)
        CardDraft(
          type: CardType.memorize,
          context: '',
          front: 'Q$i',
          back: 'A$i',
        ),
    ]);
    await settings.setNewCardsPerDay(3);
    final vm = ShellViewModel(cards, settings);
    await changeUntil(vm, () => vm.reviewCount == 3);
    await settings.setNewCardsPerDay(4);
    await changeUntil(vm, () => vm.reviewCount == 4);
    vm.dispose();
  });

  test('stops listening to the count of the day before', () async {
    var now = DateTime(2026, 12, 21, 10);
    final repo = _FailingReviewCountRepository(db);
    final vm = ShellViewModel(repo, settings, clock: () => now);
    await _waitForLimit(repo);
    expect(repo.controller.hasListener, isTrue);

    final yesterday = repo.controller;
    repo.controller = StreamController<int>();
    now = DateTime(2026, 12, 22, 8);
    vm.refreshIfDayChanged();

    // Otherwise the old count (with yesterday's limits) could replace the
    // new one on the badge.
    expect(yesterday.hasListener, isFalse);
    expect(repo.controller.hasListener, isTrue);
    vm.dispose();
  });
}

import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/lapses.dart';
import '../../helpers/test_files.dart';

void main() {
  // The second database plays the role of a new phone.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final now = DateTime.utc(2026, 12, 21, 10);
  late AppDatabase db;
  late CardRepository cards;
  late int subjectId;
  late int courseId;
  late int first;
  late int second;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    cards = CardRepository(db);
    subjectId = await SubjectRepository(db).addSubject('A');
    courseId = await CourseRepository(db)
        .addCourse(subjectId: subjectId, title: 'C', content: '');
    await cards.addCards(courseId, [
      for (final front in ['1', '2', '3'])
        CardDraft(
          type: CardType.memorize,
          context: '',
          front: front,
          back: 'b',
        ),
    ]);
    [first, second, _] = [
      for (final card in await cards.watchCardsOfCourse(courseId).first)
        card.id,
    ];
  });
  tearDown(() => db.close());

  Future<int> lapsesOf(int id) async => (await cards.getCard(id)).lapses;

  test('only the failures of a known card count', () async {
    await addReviews(db, first, 3);
    await addReviews(db, first, 2, grade: ReviewGrade.hard);
    for (final phase in [
      CardPhase.newCard,
      CardPhase.learning,
      CardPhase.relearning,
      null, // Made with SM-2.
    ]) {
      await addReviews(db, first, 10, phaseBefore: phase);
    }
    expect(await lapsesOf(first), 3);
    expect(await lapsesOf(second), 0);
  });

  test('every way to read the cards gives the count of each one', () async {
    await addReviews(db, first, 8);
    await addReviews(db, second, 2);
    Map<String, int> counts(List<Card> list) => {
      for (final card in list) card.front: card.lapses,
    };

    const all = {'1': 8, '2': 2, '3': 0};
    expect(counts(await cards.watchCardsOfCourse(courseId).first), all);
    expect(counts(await cards.watchCardsOfSubject(subjectId).first), all);
    expect(counts(await cards.getNewCards(limit: 9)), all);

    await makeKnown(db, first, now);
    await makeKnown(db, second, now);
    final before = now.add(const Duration(days: 1));
    const known = {'1': 8, '2': 2};
    expect(counts(await cards.getDueCards(before: before)), known);
    expect(
      counts(await cards.getDueCards(before: before, subjectId: subjectId)),
      known,
    );
  });

  test('the Streams follow the history alone', () async {
    for (final stream in [
      cards.watchCardsOfCourse(courseId),
      cards.watchCardsOfSubject(subjectId),
    ]) {
      final start = await lapsesOf(first);
      final seen = expectLater(
        stream.map((list) => list.first.lapses),
        emitsInOrder([start, start + 1]),
      );
      await pumpEventQueue();
      await addReviews(db, first, 1);
      await seen;
    }
  });

  test('cancelling a grade cancels its lapse', () async {
    await makeKnown(db, first, now);
    await addReviews(db, first, 7);
    final card = await cards.getCard(first);
    final reviewId = await cards.saveReview(
      card: card,
      newState: card.reviewState.copyWith(phase: CardPhase.relearning),
      grade: ReviewGrade.again,
      reviewedAt: now,
    );
    expect(await lapsesOf(first), 8);
    await cards.undoReview(reviewId: reviewId, cardBefore: card);
    expect(await lapsesOf(first), 7);
  });

  test('a card deleted then restored keeps its lapses', () async {
    await addReviews(db, first, 8);
    await cards.restoreCard(await cards.deleteCard(first));
    expect(await lapsesOf(first), 8);
  });

  test('a backup keeps the lapses', () async {
    await addReviews(db, first, 8);
    await addReviews(db, first, 5, phaseBefore: null);
    await addReviews(db, first, 5, phaseBefore: CardPhase.relearning);
    final files = FakeBackupFiles();
    await BackupRepository(db, files).export(BackupDestination.otherApp);

    final newDb = AppDatabase(NativeDatabase.memory());
    addTearDown(newDb.close);
    files.toChoose = files.shared;
    final backups = BackupRepository(newDb, files);
    await backups.restore((await backups.choose())!);
    expect((await CardRepository(newDb).getCard(first)).lapses, 8);
  });
}

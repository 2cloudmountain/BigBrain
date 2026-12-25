import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/sm2_scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'test_ai.dart';

/// The whole app on an in-memory database, for the widget tests.
class TestApp {
  TestApp({AiRepository? ai}) : ai = ai ?? testAiRepository() {
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    cards = CardRepository(db);
  }

  // closeStreamsSynchronously: otherwise db.close() would never end, because
  // the time is simulated in a widget test.
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  late final SubjectRepository subjects;
  late final CourseRepository courses;
  late final CardRepository cards;
  final AiRepository ai;

  /// Adds a course with [count] cards: "Question 1" / "Réponse 1"...
  Future<int> addCourse(int subjectId, String title, {int count = 0}) async {
    final courseId = await courses.addCourse(
      subjectId: subjectId,
      title: title,
      content: 'Texte de $title',
    );
    await cards.addCards(courseId, [
      for (var i = 1; i <= count; i++)
        CardDraft(
          type: CardType.memorize,
          context: 'Contexte $i',
          front: 'Question $i',
          back: 'Réponse $i',
        ),
    ]);
    return courseId;
  }

  /// Shows the app at the address [location].
  Future<void> open(WidgetTester tester, String location) async {
    // The router is shared by all the tests: go there before drawing, so that
    // the screen left by the previous test is not built.
    router.go(location);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SubjectRepository>.value(value: subjects),
          Provider<CourseRepository>.value(value: courses),
          Provider<CardRepository>.value(value: cards),
          Provider<AiRepository>.value(value: ai),
          Provider<Scheduler>.value(value: const Sm2Scheduler()),
        ],
        child: const BigBrainApp(),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// To call at the end of each test.
  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    await db.close();
  }
}

/// A text drawn by MathMarkdown (find.text does not see it).
Finder findMarkdown(String text) =>
    find.textContaining(text, findRichText: true);

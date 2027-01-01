import 'dart:async';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/routing/notification_taps.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/chat/conversation_screen.dart';
import 'package:big_brain/ui/chat/conversations_screen.dart';
import 'package:big_brain/ui/core/design/pending_photos.dart';
import 'package:big_brain/ui/core/design/pick_field.dart';
import 'package:big_brain/ui/course_reader/course_reader_screen.dart';
import 'package:big_brain/ui/generation/generation_screen.dart';
import 'package:big_brain/ui/new_course/new_course_screen.dart';
import 'package:big_brain/ui/subjects/subject_picker_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/scripted_chat.dart';
import '../helpers/test_app.dart';
import '../helpers/test_files.dart';

void main() {
  /// A generation run until its end or its first error. Returns its id.
  Future<int> addFinished(
    WidgetTester tester,
    TestApp app, [
    String name = 'Algèbre',
  ]) async {
    final id = await app.generations.addGeneration(
      subjectId: await app.subjects.addSubject(name),
      files: [AiFile(AiFileType.jpeg, Uint8List(1))],
    );
    unawaited(app.generator.run(id));
    // The time is simulated: the fake AI only answers when it is moved.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    return id;
  }

  Future<void> tap(
    WidgetTester tester,
    TestApp app,
    GenerationTapTarget target,
    int id,
  ) async {
    final taps = NotificationTaps(
      router: router,
      generations: app.generations,
      courses: app.courses,
    );
    // Not awaited: it may be waiting for the answer to a question.
    unawaited(taps.open((target: target, generationId: id)));
    await tester.pumpAndSettle();
  }

  testWidgets('progress opens its screen once, "ready" the course', (
    tester,
  ) async {
    final app = TestApp();
    final id = await addFinished(tester, app);
    await app.open(tester, Routes.settings);

    await tap(tester, app, GenerationTapTarget.progress, id);
    await tap(tester, app, GenerationTapTarget.progress, id);
    expect(find.byType(GenerationScreen), findsOneWidget);
    // Opened once: one "back" is enough.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(GenerationScreen), findsNothing);
    expect(router.state.uri.path, Routes.settings);

    await tap(tester, app, GenerationTapTarget.course, id);
    expect(find.byType(CourseReaderScreen), findsOneWidget);

    // Again from there: a page opened inside a tab is not work to lose.
    await tap(tester, app, GenerationTapTarget.course, id);
    expect(find.byType(CourseReaderScreen), findsOneWidget);
    expect(find.byType(GenerationScreen), findsNothing);

    await tap(tester, app, GenerationTapTarget.courses, 0);
    expect(router.state.uri.path, Routes.courses);
    await app.close(tester);
  });

  testWidgets('an unknown id shows a message', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.courses);
    await tap(tester, app, GenerationTapTarget.course, 99);
    expect(find.text('Cet envoi n’existe plus.'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the pages not sent are not lost', (tester) async {
    final app = TestApp();
    final id = await addFinished(tester, app);
    app.picker.photos = [testPhoto(1)];
    await app.open(tester, Routes.courses);
    await tester.tap(find.text('Nouveau cours'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();

    // The progress screen, above the pages.
    await tap(tester, app, GenerationTapTarget.course, id);
    expect(find.byType(GenerationScreen), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(NewCourseScreen), findsOneWidget);
    expect(find.text('Page 1'), findsOneWidget);

    // The question of the screen, as with "back".
    await tap(tester, app, GenerationTapTarget.courses, 0);
    expect(find.text('Quitter sans envoyer ?'), findsOneWidget);
    await app.close(tester);
  });

  /// Opens the new course screen with one page not sent.
  Future<void> addPage(WidgetTester tester, TestApp app) async {
    app.picker.photos = [testPhoto(1)];
    await app.open(tester, Routes.courses);
    await tester.tap(find.text('Nouveau cours'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
  }

  /// Opens the editor of a card and changes its question.
  Future<void> editCard(WidgetTester tester, TestApp app) async {
    final card = (await app.db.select(app.db.cards).get()).first;
    await app.open(tester, Routes.cards);
    unawaited(router.push(Routes.editCard(card.id)));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Question neuve');
    await tester.pumpAndSettle();
  }

  Future<void> openCourse(WidgetTester tester) async {
    await tester.ensureVisible(find.text('Ouvrir le cours'));
    await tester.tap(find.text('Ouvrir le cours'));
    await tester.pumpAndSettle();
  }

  for (final (name, startWork, question, work) in [
    ('pages', addPage, 'Quitter sans envoyer ?', 'Page 1'),
    ('card', editCard, 'Quitter sans enregistrer\u00A0?', 'Question neuve'),
  ]) {
    testWidgets('"open the course" above unsaved work ($name): refused', (
      tester,
    ) async {
      final app = TestApp();
      final id = await addFinished(tester, app);
      await startWork(tester, app);
      await tap(tester, app, GenerationTapTarget.course, id);
      await openCourse(tester);
      expect(find.text(question), findsOneWidget);

      await tester.tap(find.text('Rester'));
      await tester.pumpAndSettle();
      expect(find.byType(GenerationScreen), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(GenerationScreen), findsNothing);
      expect(find.text(work), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('"open the course" above unsaved work ($name): accepted', (
      tester,
    ) async {
      final app = TestApp();
      final id = await addFinished(tester, app);
      await startWork(tester, app);
      await tap(tester, app, GenerationTapTarget.course, id);
      await openCourse(tester);
      await tester.tap(find.text('Quitter'));
      await tester.pumpAndSettle();
      expect(find.byType(CourseReaderScreen), findsOneWidget);
      expect(find.byType(GenerationScreen), findsNothing);
      expect(find.text(work, skipOffstage: false), findsNothing);
      await app.close(tester);
    });

    testWidgets('giving up above unsaved work ($name) returns to it', (
      tester,
    ) async {
      var isOnline = true;
      final app = TestApp(
        ask: (request) => isOnline
            ? exampleAi.ask(request)
            : throw const AiException(AiErrorKind.network),
      );
      await addFinished(tester, app);
      isOnline = false;
      final failed = await addFinished(tester, app, 'Analyse');
      await startWork(tester, app);
      await tap(tester, app, GenerationTapTarget.progress, failed);
      await tester.tap(find.byTooltip('Abandonner ce cours'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Abandonner'));
      await tester.pumpAndSettle();
      expect(find.byType(GenerationScreen), findsNothing);
      expect(find.text(work), findsOneWidget);
      expect(await app.generations.getGeneration(failed), isNull);
      await app.close(tester);
    });
  }

  group('a question not sent in a conversation:', () {
    const question = 'Quitter sans envoyer\u00A0?';
    const draft = 'Pourquoi cette suite converge ?';

    Future<void> openConversation(WidgetTester tester, TestApp app) async {
      await app.open(tester, Routes.chat);
      unawaited(router.push(Routes.newConversation));
      await tester.pumpAndSettle();
    }

    Finder inConversation(Finder finder) =>
        find.descendant(of: find.byType(ConversationScreen), matching: finder);

    Future<void> write(WidgetTester tester, TestApp app, String text) async {
      await openConversation(tester, app);
      await tester.enterText(inConversation(find.byType(TextField)), text);
      await tester.pumpAndSettle();
    }

    Future<void> choosePhoto(WidgetTester tester) async {
      await tester.tap(inConversation(find.byTooltip('Ajouter une photo')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galerie'));
    }

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets('the text stays under the progress screen', (tester) async {
      final app = TestApp();
      final id = await addFinished(tester, app);
      await write(tester, app, draft);

      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(GenerationScreen), findsOneWidget);
      // Again, now that the conversation is hidden.
      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(GenerationScreen), findsOneWidget);
      await back(tester);
      expect(find.byType(GenerationScreen), findsNothing);
      expect(find.text(draft), findsOneWidget);

      // An ordinary "back" asks nothing.
      await back(tester);
      expect(find.byType(ConversationScreen), findsNothing);
      expect(find.text(question), findsNothing);
      // And nothing is left to protect.
      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(CourseReaderScreen), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('a photo without text stays too', (tester) async {
      final app = TestApp();
      final id = await addFinished(tester, app);
      app.picker.photos = [testPhoto(1)];
      await openConversation(tester, app);
      await choosePhoto(tester);
      await tester.pumpAndSettle();

      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(GenerationScreen), findsOneWidget);
      await back(tester);
      expect(find.text('1 photo'), findsOneWidget);

      await tester.tap(find.byTooltip('Supprimer la photo'));
      await tester.pumpAndSettle();
      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(CourseReaderScreen), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('a photo still being prepared is not lost', (tester) async {
      final app = TestApp();
      final id = await addFinished(tester, app);
      app.picker.photos = [testPhoto(1)];
      final gate = Completer<void>();
      await app.open(
        tester,
        Routes.chat,
        pages: PageRepository(
          app.picker,
          shrink: (bytes) async {
            await gate.future;
            return bytes;
          },
        ),
      );
      unawaited(router.push(Routes.newConversation));
      await tester.pumpAndSettle();
      await choosePhoto(tester);
      // No pumpAndSettle: the ring turns until the photo is ready.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(PendingPhotos), findsOneWidget);

      await NotificationTaps(
        router: router,
        generations: app.generations,
        courses: app.courses,
      ).open((target: GenerationTapTarget.course, generationId: id));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.byType(GenerationScreen), findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      await back(tester);
      expect(find.text('1 photo'), findsOneWidget);
      await app.close(tester);
    });

    for (final text in ['', ' \n ']) {
      testWidgets('a blank draft ("${text.trim()}", ${text.length}) blocks '
          'nothing', (tester) async {
        final app = TestApp();
        final id = await addFinished(tester, app);
        await write(tester, app, text);
        await tap(tester, app, GenerationTapTarget.course, id);
        expect(find.byType(CourseReaderScreen), findsOneWidget);
        expect(find.byType(GenerationScreen), findsNothing);
        await app.close(tester);
      });
    }

    testWidgets('the draft of the Tchat tab blocks nothing, and stays', (
      tester,
    ) async {
      final app = TestApp();
      final id = await addFinished(tester, app);
      await app.open(tester, Routes.chat);
      await tester.enterText(
        find.descendant(
          of: find.byType(ConversationsScreen),
          matching: find.byType(TextField),
        ),
        draft,
      );
      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(CourseReaderScreen), findsOneWidget);
      router.go(Routes.chat);
      await tester.pumpAndSettle();
      expect(find.text(draft), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('"courses in progress" asks', (tester) async {
      final app = TestApp();
      final id = await addFinished(tester, app);
      await write(tester, app, draft);

      // From the progress screen: back to the draft, like "back".
      await tap(tester, app, GenerationTapTarget.progress, id);
      await tap(tester, app, GenerationTapTarget.courses, 0);
      expect(find.byType(GenerationScreen), findsNothing);
      expect(find.text(question), findsNothing);
      expect(find.text(draft), findsOneWidget);

      await tap(tester, app, GenerationTapTarget.courses, 0);
      expect(find.text(question), findsOneWidget);
      await tester.tap(find.text('Rester'));
      await tester.pumpAndSettle();
      expect(find.text(draft), findsOneWidget);

      await tap(tester, app, GenerationTapTarget.courses, 0);
      await tester.tap(find.text('Quitter'));
      await tester.pumpAndSettle();
      expect(router.state.uri.path, Routes.courses);
      expect(
        find.byType(ConversationScreen, skipOffstage: false),
        findsNothing,
      );
      await app.close(tester);
    });

    testWidgets('a correction is not given up by "courses in progress"', (
      tester,
    ) async {
      final app = TestApp();
      final conversation = await addConversation(app);
      await app.open(tester, Routes.chat);
      unawaited(router.push(Routes.conversation(conversation)));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Modifier la question'));
      await tester.pumpAndSettle();
      await tester.enterText(inConversation(find.byType(TextField)), draft);
      await tester.pumpAndSettle();

      await tap(tester, app, GenerationTapTarget.courses, 0);
      expect(find.text(question), findsOneWidget);
      await tester.tap(find.text('Rester'));
      await tester.pumpAndSettle();
      expect(find.text(draft), findsOneWidget);

      // "Back" still only gives up the correction, without a question.
      await back(tester);
      expect(find.text(question), findsNothing);
      expect(find.byType(ConversationScreen), findsOneWidget);
      expect(find.text(draft), findsNothing);
      await app.close(tester);
    });

    for (final button in ['Ouvrir le cours', 'Voir les fiches']) {
      testWidgets('"$button" asks', (tester) async {
        final app = TestApp();
        var id = await addFinished(tester, app);
        if (button == 'Voir les fiches') {
          final courseId = await app.addCourse(
            await app.subjects.addSubject('Analyse'),
            'Suites',
          );
          id = (await app.generations.addCardsGeneration(courseId))!.id;
          unawaited(app.generator.run(id));
          for (var i = 0; i < 5; i++) {
            await tester.pump(const Duration(milliseconds: 1));
          }
        }
        await write(tester, app, draft);
        await tap(tester, app, GenerationTapTarget.course, id);

        Future<void> press() async {
          await tester.ensureVisible(find.text(button));
          await tester.tap(find.text(button));
          await tester.pumpAndSettle();
          expect(find.text(question), findsOneWidget);
        }

        await press();
        await tester.tap(find.text('Rester'));
        await tester.pumpAndSettle();
        expect(find.byType(GenerationScreen), findsOneWidget);
        await back(tester);
        expect(find.text(draft), findsOneWidget);

        await tap(tester, app, GenerationTapTarget.course, id);
        await press();
        await tester.tap(find.text('Quitter'));
        await tester.pumpAndSettle();
        expect(find.byType(GenerationScreen), findsNothing);
        expect(
          find.byType(ConversationScreen, skipOffstage: false),
          findsNothing,
        );
        await app.close(tester);
      });
    }
  });

  group('folders:', () {
    late TestApp app;
    late int year;
    late int analysis;
    late int other;

    /// Two folders at the root, and "Analyse" inside the first one.
    Future<void> addFolders() async {
      year = await app.subjects.addSubject('Semestre 1');
      analysis = await app.subjects.addSubject('Analyse', parentId: year);
      other = await app.subjects.addSubject('Semestre 2');
    }

    Future<int> addGeneration(int folder) => app.generations.addGeneration(
      subjectId: folder,
      files: [AiFile(AiFileType.jpeg, Uint8List(1))],
    );

    Future<void> work(WidgetTester tester) async {
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 1));
      }
    }

    Future<void> back(WidgetTester tester) async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    testWidgets('a course in a nested folder, then back up to the root', (
      tester,
    ) async {
      app = TestApp();
      await addFolders();
      final id = await addGeneration(analysis);
      unawaited(app.generator.run(id));
      await work(tester);
      await app.open(tester, Routes.settings);

      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(CourseReaderScreen), findsOneWidget);
      for (final location in [
        Routes.subjectCourses(analysis),
        Routes.subjectCourses(year),
        Routes.courses,
      ]) {
        await back(tester);
        expect(router.state.uri.path, location);
      }
      await app.close(tester);
    });

    testWidgets('the course was moved since its notification', (tester) async {
      app = TestApp();
      await addFolders();
      final id = await addGeneration(analysis);
      unawaited(app.generator.run(id));
      await work(tester);
      final courseId = (await app.generations.getGeneration(id))!.courseId!;
      await app.courses.moveCourse(courseId, other);
      await app.open(tester, Routes.courses);

      await tap(tester, app, GenerationTapTarget.course, id);
      expect(router.state.uri.path, Routes.courseReader(other, courseId));
      await back(tester);
      expect(router.state.uri.path, Routes.subjectCourses(other));
      await app.close(tester);
    });

    for (final isDeleted in [false, true]) {
      testWidgets(
        'the target folder is ${isDeleted ? 'deleted' : 'moved'} during the '
        'work',
        (tester) async {
          final gate = Completer<void>();
          var calls = 0;
          app = TestApp(
            ask: (request) async {
              calls++;
              await gate.future;
              return exampleAi.ask(request);
            },
          );
          await addFolders();
          final id = await addGeneration(analysis);
          unawaited(app.generator.run(id));
          await work(tester);
          expect(calls, 1);
          if (isDeleted) {
            // Its parent is deleted, and so everything inside.
            await app.subjects.deleteSubject(year);
          } else {
            await app.subjects.moveSubject(analysis, parentId: other);
          }
          gate.complete();
          await work(tester);
          await app.open(tester, Routes.courses);
          await tap(tester, app, GenerationTapTarget.course, id);

          if (isDeleted) {
            // No other paid call, no course, and a clear message.
            expect(calls, 1);
            expect(await app.db.select(app.db.courses).get(), isEmpty);
            expect(find.text('Cet envoi n’existe plus.'), findsOneWidget);
          } else {
            expect(find.byType(CourseReaderScreen), findsOneWidget);
            await back(tester);
            expect(router.state.uri.path, Routes.subjectCourses(analysis));
            await back(tester);
            expect(router.state.uri.path, Routes.subjectCourses(other));
          }
          await app.close(tester);
        },
      );
    }

    testWidgets('the folder picker is closed, not left above the course', (
      tester,
    ) async {
      app = TestApp();
      await addFolders();
      final id = await addGeneration(analysis);
      unawaited(app.generator.run(id));
      await work(tester);
      await app.open(tester, Routes.subjectCourses(year));
      await tester.tap(find.byTooltip('Options du dossier'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Déplacer').last);
      await tester.pumpAndSettle();
      expect(find.byType(SubjectPickerScreen), findsOneWidget);

      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(SubjectPickerScreen), findsNothing);
      expect(find.byType(CourseReaderScreen), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('pages not sent, under the folder picker, are not lost', (
      tester,
    ) async {
      app = TestApp();
      await addFolders();
      final id = await addGeneration(analysis);
      unawaited(app.generator.run(id));
      await work(tester);
      await addPage(tester, app);
      await tester.tap(find.byType(PickField));
      await tester.pumpAndSettle();
      expect(find.byType(SubjectPickerScreen), findsOneWidget);

      await tap(tester, app, GenerationTapTarget.course, id);
      expect(find.byType(GenerationScreen), findsOneWidget);
      await back(tester);
      expect(find.byType(SubjectPickerScreen), findsOneWidget);

      // "Courses in progress" closes the picker, then asks.
      await tap(tester, app, GenerationTapTarget.courses, 0);
      expect(find.text('Page 1'), findsOneWidget);
      await tap(tester, app, GenerationTapTarget.courses, 0);
      expect(find.text('Quitter sans envoyer ?'), findsOneWidget);
      await app.close(tester);
    });

    for (final (action, isPicker) in [
      ('Déplacer', true),
      ('Renommer', false),
    ]) {
      testWidgets('"$action" under the progress screen: not left above the '
          'course', (tester) async {
        app = TestApp();
        await addFolders();
        final id = await addGeneration(analysis);
        unawaited(app.generator.run(id));
        await work(tester);
        final courseId = (await app.generations.getGeneration(id))!.courseId!;

        /// The progress screen, above the folder picker or the dialog.
        Future<void> openProgress() async {
          await app.open(tester, Routes.subjectCourses(year));
          await tester.tap(find.byTooltip('Options du dossier'));
          await tester.pumpAndSettle();
          await tester.tap(find.text(action).last);
          await tester.pumpAndSettle();
          await tap(tester, app, GenerationTapTarget.progress, id);
          expect(find.byType(GenerationScreen), findsOneWidget);
        }

        void expectOnlyTheCourse() {
          expect(
            router.state.uri.path,
            Routes.courseReader(analysis, courseId),
          );
          expect(find.byType(CourseReaderScreen), findsOneWidget);
          expect(find.byType(GenerationScreen), findsNothing);
          expect(
            find.byType(isPicker ? SubjectPickerScreen : AlertDialog),
            findsNothing,
          );
        }

        await openProgress();
        await openCourse(tester);
        expectOnlyTheCourse();

        await openProgress();
        await tap(tester, app, GenerationTapTarget.course, id);
        expectOnlyTheCourse();
        await app.close(tester);
      });
    }
  });
}

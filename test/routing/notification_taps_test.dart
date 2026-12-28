import 'dart:async';
import 'dart:typed_data';

import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/routing/notification_taps.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/course_reader/course_reader_screen.dart';
import 'package:big_brain/ui/generation/generation_screen.dart';
import 'package:big_brain/ui/new_course/new_course_screen.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_app.dart';
import '../helpers/test_files.dart';

void main() {
  /// A finished generation. Returns its id.
  Future<int> addFinished(WidgetTester tester, TestApp app) async {
    final id = await app.generations.addGeneration(
      subjectId: await app.subjects.addSubject('Algèbre'),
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
    await taps.open((target: target, generationId: id));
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
}

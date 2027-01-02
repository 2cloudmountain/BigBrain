import 'dart:async';
import 'dart:typed_data';

import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/use_cases/course_generator.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/art_panel.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/status_line.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  /// The marks of the pages received by the AI (see testPhoto).
  List<int> marks(AiRequest request) => [
    for (final file in request.files) file.bytes.last,
  ];

  bool canSend(WidgetTester tester) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Envoyer'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  /// The default window (800 x 600) is too low to show the pages under the
  /// form.
  void useHighWindow(WidgetTester tester) {
    tester.view.physicalSize = const Size(800, 1060);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  /// Opens the screen like the user does, so that "back" has somewhere to go.
  Future<void> openNewCourse(WidgetTester tester, TestApp app) async {
    await app.open(tester, Routes.courses);
    await tester.tap(find.text('Nouveau cours'));
    await tester.pumpAndSettle();
  }

  testWidgets('3 photos, put in order, become the example course', (
    tester,
  ) async {
    useHighWindow(tester);
    final requests = <AiRequest>[];
    final app = TestApp(
      ask: (request) {
        requests.add(request);
        return exampleAi.ask(request);
      },
    );
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1), testPhoto(2), testPhoto(3)];
    await openNewCourse(tester, app);
    expect(canSend(tester), isFalse);

    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Page 3'), 200);
    expect(find.text('Page 3'), findsOneWidget);

    // The first page is dragged to the end.
    final handle = find.byIcon(Icons.drag_handle).first;
    final drag = await tester.startGesture(tester.getCenter(handle));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();

    // The only subject is already selected.
    await tester.tap(find.text('Envoyer'));
    await tester.pumpAndSettle();
    expect(marks(requests.first), [2, 3, 1]);

    expect(find.textContaining('fiches créées'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Mon chapitre');
    await tester.ensureVisible(find.text('Ouvrir le cours'));
    await tester.tap(find.text('Ouvrir le cours'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ColoredHeader, 'Mon chapitre'), findsOneWidget);

    final course = (await app.db.select(app.db.courses).get()).single;
    expect(course.title, 'Mon chapitre');
    expect(course.content, startsWith('# Mon chapitre\n'));
    expect(await app.db.select(app.db.cards).get(), isNotEmpty);
    await app.close(tester);
  });

  for (final (choice, kind, title, hint, courseTitle) in [
    (
      'Annale',
      DocumentKind.exam,
      'Nouvelle annale',
      'Ajoutez les photos d’un seul sujet, ou son PDF.',
      'Examen d\'analyse – session de janvier',
    ),
    (
      'TD',
      DocumentKind.exercises,
      'Nouveau TD',
      'Ajoutez les photos d’une seule feuille, ou son PDF.',
      'TD 2 – Raisonnement et arithmétique',
    ),
  ]) {
    testWidgets('$choice: the pages become a correction', (tester) async {
      // High enough to see the first solution.
      tester.view.physicalSize = const Size(800, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final requests = <AiRequest>[];
      final app = TestApp(
        ask: (request) {
          requests.add(request);
          return exampleAi.ask(request);
        },
      );
      app.background.mustAskPermission = true;
      await app.subjects.addSubject('Analyse');
      app.picker.photos = [testPhoto(1)];
      await openNewCourse(tester, app);
      expect(find.text('Type de document'), findsOneWidget);
      expect(find.widgetWithText(ColoredHeader, 'Nouveau cours'), findsOne);

      await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ColoredHeader, title), findsOneWidget);
      expect(find.text(hint), findsOneWidget);
      await tester.tap(find.text('Corrigé et fiches'));

      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 200));
      }
      expect(find.textContaining('le corrigé est prêt'), findsOneWidget);
      await tester.tap(find.text('Plus tard'));
      await tester.pumpAndSettle();
      expect(
        [for (final request in requests) request.kind],
        [kind, kind, kind],
      );

      expect(find.text('Préparation du corrigé'), findsOneWidget);
      expect(find.text('Rédaction du corrigé'), findsOneWidget);
      expect(find.text('Titre du corrigé'), findsOneWidget);
      expect(find.textContaining('cours'), findsNothing);
      await tester.ensureVisible(find.text('Ouvrir le corrigé'));
      await tester.tap(find.text('Ouvrir le corrigé'));
      await tester.pumpAndSettle();
      expect(find.widgetWithText(ColoredHeader, courseTitle), findsOneWidget);
      expect(find.text('Correction'), findsWidgets);
      expect([
        for (final card in await app.db.select(app.db.cards).get()) card.type,
      ], everyElement(CardType.method));
      await app.close(tester);
    });
  }

  for (final (kind, choice, tasks, button) in [
    ('Annale', null, [AiTask.course, AiTask.review], 'Ouvrir le corrigé'),
    ('Cours', 'Cours seul', [AiTask.course, AiTask.review], 'Ouvrir le cours'),
    ('TD', 'Fiches seules', [AiTask.cards], 'Voir les fiches'),
  ]) {
    testWidgets('$kind, ${choice ?? 'nothing chosen'}: only what is asked', (
      tester,
    ) async {
      useHighWindow(tester);
      final asked = <AiTask>[];
      final app = TestApp(
        ask: (request) {
          asked.add(request.task);
          return exampleAi.ask(request);
        },
      );
      await app.subjects.addSubject('Analyse');
      app.picker.photos = [testPhoto(1)];
      await openNewCourse(tester, app);
      await tester.tap(find.text(kind));
      await tester.pumpAndSettle();
      if (choice != null) await tester.tap(find.text(choice));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer'));
      await tester.pumpAndSettle();
      expect(asked, tasks);

      await tester.enterText(find.byType(TextField), 'Mon titre');
      await tester.ensureVisible(find.text(button));
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      final course = (await app.db.select(app.db.courses).get()).single;
      expect(course.title, 'Mon titre');
      expect(course.content.isEmpty, choice == 'Fiches seules');
      expect(
        await app.db.select(app.db.cards).get(),
        choice == 'Fiches seules' ? isNotEmpty : isEmpty,
      );
      await app.close(tester);
    });
  }

  testWidgets('photos: remove, and forbid mixing with a PDF', (tester) async {
    useHighWindow(tester);
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1)];
    app.picker.pdf = XFile.fromData(Uint8List.fromList('%PDF-1'.codeUnits));
    await openNewCourse(tester, app);

    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    expect(canSend(tester), isTrue);
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer le PDF'), findsNothing);

    await tester.tap(find.byTooltip('Retirer la page 1'));
    await tester.pumpAndSettle();
    expect(canSend(tester), isFalse);

    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer le PDF'), findsOneWidget);
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsNothing);
    await app.close(tester);
  });

  testWidgets('photos leave the image cache with their page', (tester) async {
    useHighWindow(tester);
    final cache = PaintingBinding.instance.imageCache..clear();
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1), testPhoto(2)];
    await openNewCourse(tester, app);
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    int cached() => cache.currentSize + cache.pendingImageCount;
    expect(cached(), 2);

    await tester.tap(find.byTooltip('Retirer la page 1'));
    await tester.pumpAndSettle();
    expect(cached(), 1);

    await app.close(tester);
    expect(cached(), 0);
  });

  testWidgets('without any subject, the field says what to do', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.newCourse);
    expect(find.text('Créez d’abord un dossier.'), findsOneWidget);
    await app.close(tester);

    final other = TestApp();
    await other.subjects.addSubject('Algèbre');
    await other.subjects.addSubject('Analyse');
    await other.open(tester, Routes.newCourse);
    expect(find.text('Choisissez un dossier.'), findsOneWidget);
    await other.close(tester);
  });

  testWidgets('a subject created here is selected', (tester) async {
    useHighWindow(tester);
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    await app.subjects.addSubject('Topologie');
    app.picker.photos = [testPhoto(1)];
    await openNewCourse(tester, app);
    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    expect(canSend(tester), isFalse); // Two subjects: the user must choose.

    await tester.tap(find.text('Choisissez un dossier.'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Nouveau dossier'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Analyse');
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choisir ce dossier'));
    await tester.pumpAndSettle();
    expect(find.text('Analyse'), findsOneWidget);
    expect(canSend(tester), isTrue);
    await app.close(tester);
  });

  testWidgets('back asks before losing the pages', (tester) async {
    useHighWindow(tester);
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    // Android closed the app while the camera was open: the photo comes back.
    app.picker.lostPhotos = [testPhoto(1)];
    await openNewCourse(tester, app);
    expect(find.text('Page 1'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Dossiers'), findsOneWidget);
    await app.close(tester);
  });

  for (final size in [const Size(740, 360), const Size(320, 568)]) {
    testWidgets('fits with large text: $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = TestApp(ask: (_) => Completer<AiResponse>().future);
      final subject = await app.subjects.addSubject(
        'Une matière avec un nom vraiment très long',
      );
      app.picker.photos = [testPhoto(1), testPhoto(2)];
      await app.open(tester, Routes.newCourse);
      for (final (choice, title) in [
        ('TD', 'Nouveau TD'),
        ('Cours', 'Nouveau cours'),
        ('Annale', 'Nouvelle annale'),
      ]) {
        await tester.ensureVisible(find.text(choice));
        await tester.pumpAndSettle();
        await tester.tap(find.text(choice));
        await tester.pumpAndSettle();
        expect(
          find.widgetWithText(ColoredHeader, title, skipOffstage: false),
          findsOneWidget,
        );
      }
      await tester.ensureVisible(find.text('Galerie'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();

      final id = await app.generator.start(
        subjectId: subject,
        files: [AiFile(AiFileType.jpeg, Uint8List(1))],
        kind: DocumentKind.exam,
      );
      router.go(Routes.generation(id));
      // Not pumpAndSettle: the progress circle never stops.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Rédaction du corrigé'), findsOneWidget);
      await app.close(tester);
    });
  }

  testWidgets('preparing photos shows status line with ring', (tester) async {
    useHighWindow(tester);
    final shrinkGate = Completer<void>();
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1), testPhoto(2)];

    router.go(Routes.newCourse);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SubjectRepository>.value(value: app.subjects),
          Provider<CourseRepository>.value(value: app.courses),
          Provider<CardRepository>.value(value: app.cards),
          Provider<AiRepository>.value(value: app.ai),
          Provider<GenerationRepository>.value(value: app.generations),
          Provider<CourseGenerator>.value(value: app.generator),
          Provider<GenerationBackground>.value(value: app.background),
          Provider<PageRepository>.value(
            value: PageRepository(
              app.picker,
              shrink: (bytes) async {
                await shrinkGate.future;
                return bytes;
              },
            ),
          ),
          Provider<Scheduler>.value(value: const FsrsScheduler()),
        ],
        child: const BigBrainApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('Ajoutez les photos du cours, ou un seul PDF.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Galerie'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      find.text('Préparation des photos (2 restantes)...'),
      findsOneWidget,
    );
    expect(find.byType(StatusRing), findsOneWidget);
    expect(canSend(tester), isFalse);

    shrinkGate.complete();
    await tester.pumpAndSettle();
    expect(find.text('Préparation des photos (2 restantes)...'), findsNothing);
    await tester.scrollUntilVisible(
      find.text(
        'Faites glisser les poignées pour mettre les pages dans l’ordre.',
      ),
      200,
    );
    expect(
      find.text(
        'Faites glisser les poignées pour mettre les pages dans l’ordre.',
      ),
      findsOneWidget,
    );
    await app.close(tester);
  });

  testWidgets('wide window uses 380 dp left header column', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1), testPhoto(2)];
    await app.open(tester, Routes.newCourse);

    final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
    expect(header.isWideColumn, isTrue);
    expect(
      tester.getSize(find.byType(ColoredHeader)).width,
      AppSizes.wideHeaderWidth,
    );
    expect(
      tester.getSize(find.byType(ArtPanel)),
      const Size(AppSizes.wideHeaderWidth, AppSizes.wideHeaderWidth),
    );

    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);
    expect(canSend(tester), isTrue);
    await app.close(tester);
  });

  for (final brightness in [Brightness.light, Brightness.dark]) {
    testWidgets('dialogs and states fit in $brightness mode', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final app = TestApp();
      await app.subjects.addSubject('Algèbre');
      app.picker.pdf = XFile.fromData(
        Uint8List.fromList('%PDF-1'.codeUnits),
        name: 'cours_tres_long_chapitre_1.pdf',
      );
      await openNewCourse(tester, app);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      final expectedColors = brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light;
      expect(scaffold.backgroundColor, expectedColors.paper);
      expect(find.byType(ArtPanel), findsOneWidget);

      // Open the "Nouveau dossier" dialog of the folder picker: no overflow.
      await tester.ensureVisible(find.text('Algèbre'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Algèbre'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Nouveau dossier'));
      await tester.pumpAndSettle();
      expect(find.text('Nouveau dossier'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();

      // Add a PDF and open the leave confirmation dialog.
      await tester.ensureVisible(find.text('PDF'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PDF'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byTooltip('Retirer le PDF'),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byTooltip('Retirer le PDF'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Quitter sans envoyer ?'), findsOneWidget);
      await tester.tap(find.text('Rester'));
      await tester.pumpAndSettle();
      await app.close(tester);
    });
  }

  /// Sends one photo, up to the question about the notifications.
  Future<void> sendOnePhoto(WidgetTester tester, TestApp app) async {
    useHighWindow(tester);
    app.picker.photos = [testPhoto(1)];
    await openNewCourse(tester, app);
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Envoyer'));
    // Not pumpAndSettle: the ring of the button turns behind the dialog.
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  for (final (button, requests) in [('Continuer', 1), ('Plus tard', 0)]) {
    testWidgets('notifications explained once, answer: $button', (
      tester,
    ) async {
      final app = TestApp();
      app.background.mustAskPermission = true;
      await app.subjects.addSubject('Algèbre');
      await sendOnePhoto(tester, app);

      expect(find.text('Suivre la préparation'), findsOneWidget);
      // The generation did not wait for the answer.
      expect(app.background.log, isNotEmpty);
      expect(app.background.permissionRequests, 0);
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      expect(app.background.permissionRequests, requests);
      expect(find.textContaining('fiches créées'), findsOneWidget);

      // The second course: no question.
      router.go(Routes.courses);
      await tester.pumpAndSettle();
      await sendOnePhoto(tester, app);
      expect(find.text('Suivre la préparation'), findsNothing);
      await tester.pumpAndSettle();
      expect(app.background.permissionRequests, requests);
      expect(await app.db.select(app.db.courses).get(), hasLength(2));
      await app.close(tester);
    });
  }
}

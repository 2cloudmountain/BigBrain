import 'dart:io';
import 'dart:async';

import 'package:big_brain/data/services/database/app_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:big_brain/data/repositories/browsing_memory_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/art_panel.dart';
import 'package:big_brain/ui/core/design/giant_word.dart';
import 'package:big_brain/ui/core/design/status_line.dart';
import 'package:big_brain/ui/core/design/subject_band.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:big_brain/ui/subjects/subjects_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';

void main() {
  Future<List<String>> names(TestApp app) async => [
    for (final row in await app.db.select(app.db.subjects).get()) row.name,
  ];

  testWidgets('a refused name stays in the dialog and can be corrected', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Analyse');
    await app.open(tester, Routes.courses);

    await tester.tap(find.byTooltip('Nouveau dossier'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'analyse');
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();

    expect(
      find.text('Un dossier s’appelle déjà « analyse » ici.'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'analyse'), findsOneWidget);

    // Typing hides the message; a free name closes the dialog.
    await tester.enterText(find.byType(TextField), 'Analyse 2');
    await tester.pumpAndSettle();
    expect(find.textContaining('Un dossier s’appelle'), findsNothing);
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(await names(app), ['Analyse', 'Analyse 2']);
    expect(find.text('Analyse 2'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('renames a subject, starting from its current name', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Analyse');
    await app.open(tester, Routes.courses);

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renommer'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Analyse'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Algèbre');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(await names(app), ['Algèbre']);
    await app.close(tester);
  });

  testWidgets('deletes a subject only after confirmation', (tester) async {
    final app = TestApp();
    await app.subjects.addSubject('Analyse');
    await app.open(tester, Routes.courses);

    Future<void> choose(String button) async {
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(button),
        ),
      );
      await tester.pumpAndSettle();
    }

    await choose('Annuler');
    expect(await names(app), ['Analyse']);
    await choose('Supprimer');
    expect(await names(app), isEmpty);
    expect(find.textContaining('Aucun dossier'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a new folder in the middle changes no other color', (
    tester,
  ) async {
    final app = TestApp();
    for (final name in ['Analyse', 'Logique', 'Physique']) {
      await app.subjects.addSubject(name);
    }
    await app.open(tester, Routes.courses);
    Map<String, Color> colors() => {
      for (final band in tester.widgetList<SubjectBand>(
        find.byType(SubjectBand),
      ))
        band.name: band.flatColor,
    };
    final before = colors();
    expect(before, hasLength(3));

    await app.subjects.addSubject('Algèbre');
    await app.subjects.addSubject('Chimie');
    await tester.pumpAndSettle();

    final after = colors();
    expect(after.keys, ['Algèbre', 'Analyse', 'Chimie', 'Logique', 'Physique']);
    for (final MapEntry(key: name, value: color) in before.entries) {
      expect(after[name], color, reason: name);
    }
    final shown = after.values.toList();
    for (var i = 1; i < shown.length; i++) {
      expect(shown[i], isNot(shown[i - 1]));
    }
    await app.close(tester);
  });

  testWidgets('loading and error states follow DESIGN.md', (tester) async {
    final controller = StreamController<List<Subject>>();
    addTearDown(controller.close);

    final app = TestApp();
    final repo = _FakeSubjectRepository(controller.stream);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SubjectRepository>.value(value: repo),
          Provider<CourseRepository>.value(value: app.courses),
          Provider<BrowsingMemoryRepository>.value(value: app.memory),
        ],
        child: MaterialApp(theme: lightTheme, home: const SubjectsScreen()),
      ),
    );

    // Loading state shows StatusRing centered on page background.
    expect(find.byType(StatusRing), findsOneWidget);

    // Error state shows Template F frieze + exact message.
    controller.addError(Exception('boom'));
    await tester.pump();
    expect(find.byType(ArtFrieze), findsOneWidget);
    expect(find.text('Impossible de lire les dossiers.'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('split title is exposed as one header word to screen readers', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    await app.open(tester, Routes.courses);

    final semantics = tester.getSemantics(find.bySemanticsLabel('Dossiers'));
    expect(semantics.label, 'Dossiers');
    expect(semantics.flagsCollection.isHeader, isTrue);
    await app.close(tester);
  });

  testWidgets(
    '12 subjects scroll to the last one without hiding it, and collapse header',
    (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final app = TestApp();
      for (var i = 1; i <= 12; i++) {
        await app.subjects.addSubject(
          i == 12
              ? 'Zzz Dernière matière avec un nom particulièrement long'
              : 'Matière ${i.toString().padLeft(2, '0')}',
        );
      }
      await app.open(tester, Routes.courses);

      // Initially expanded: full-width PrimaryActionBlock, no CompactActionSquare.
      expect(find.byType(PrimaryActionBlock), findsOneWidget);
      expect(find.byType(CompactActionSquare), findsNothing);

      // Scroll all the way down to the 12th subject.
      final lastFinder = find.text(
        'Zzz Dernière matière avec un nom particulièrement long',
      );
      await tester.scrollUntilVisible(
        lastFinder,
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      // Collapsed 64 dp bar replaces the giant word and bottom action block.
      expect(find.byType(CompactActionSquare), findsOneWidget);
      expect(find.byType(PrimaryActionBlock), findsNothing);
      expect(lastFinder.hitTestable(), findsOneWidget);
      await app.close(tester);
    },
  );

  for (final (label, size, textScale, brightness) in [
    ('320x568 @ 200% light', const Size(320, 568), 2.0, Brightness.light),
    ('320x568 @ 200% dark', const Size(320, 568), 2.0, Brightness.dark),
    ('740x360 landscape', const Size(740, 360), 1.0, Brightness.light),
    ('740x360 @ 200%', const Size(740, 360), 2.0, Brightness.dark),
    ('1200x760 wide light', const Size(1200, 760), 1.0, Brightness.light),
    ('1200x760 wide dark', const Size(1200, 760), 1.0, Brightness.dark),
  ]) {
    testWidgets('subjects screen fits without overflow: $label', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final pending = Completer<AiResponse>();
      final app = TestApp(ask: (_) => pending.future);
      final s1 = await app.subjects.addSubject(
        'Une matière au nom très long pour vérifier le retour à la ligne',
      );
      await app.subjects.addSubject('Analyse');
      await app.subjects.addSubject('Probabilités');
      await app.subjects.addSubject('Topologie');
      await app.open(tester, Routes.courses);

      // Start a generation after opening so pumpAndSettle inside open() finishes
      // before the infinite StatusRing animation begins.
      final genId = await app.generations.addGeneration(
        subjectId: s1,
        files: [AiFile(AiFileType.jpeg, Uint8List(1))],
      );
      final work = app.generator.run(genId);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.bySemanticsLabel('Dossiers'), findsOneWidget);

      if (size.width >= AppSizes.wideBreakpoint) {
        expect(find.text('Cours en préparation'), findsOneWidget);
        expect(find.byType(StatusRing), findsOneWidget);
        expect(find.byType(SubjectPoster), findsNWidgets(4));
        expect(find.byType(WideActionBlock), findsOneWidget);
      } else {
        // Scroll through the compact/landscape viewport so both the in-progress
        // status line and the subject bands are laid out and checked for overflow.
        await tester.scrollUntilVisible(
          find.text('Cours en préparation'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('Cours en préparation'), findsOneWidget);
        expect(find.byType(StatusRing), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('Analyse'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.byType(SubjectBand), findsWidgets);
      }

      pending.complete(const AiResponse(text: '# Fini', model: 'test'));
      await work;
      await app.close(tester);
    });
  }

  for (final count in [7, 8, 9, 12]) {
    testWidgets(
      '393x852 with $count subjects: smooth collapse without duplicate title, jump, or flicker',
      (tester) async {
        tester.view.physicalSize = const Size(393, 852);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);

        final app = TestApp();
        for (var i = 1; i <= count; i++) {
          await app.subjects.addSubject(
            'Matière ${i.toString().padLeft(2, '0')}',
          );
        }
        await app.open(tester, Routes.courses);

        final scrollable = tester.state<ScrollableState>(
          find.byType(Scrollable).first,
        );
        final initialMaxExtent = scrollable.position.maxScrollExtent;
        final giantBottomAtStart = tester
            .getBottomLeft(find.byType(GiantWord))
            .dy;

        var transitions = 0;
        var wasCollapsed = false;

        Future<void> checkAtOffset(double target) async {
          scrollable.position.jumpTo(
            target.clamp(0.0, scrollable.position.maxScrollExtent),
          );
          await tester.pumpAndSettle();

          // Scroll range must never jump when toggling the bar/action block.
          expect(scrollable.position.maxScrollExtent, initialMaxExtent);

          final isCollapsed = find
              .byType(CompactActionSquare)
              .evaluate()
              .isNotEmpty;
          if (isCollapsed != wasCollapsed) {
            transitions++;
            wasCollapsed = isCollapsed;
          }

          if (isCollapsed) {
            // Never show both the collapsed bar and any visible part of GiantWord.
            expect(
              scrollable.position.pixels,
              greaterThanOrEqualTo(giantBottomAtStart - 12),
            );
            expect(find.byType(PrimaryActionBlock), findsNothing);
          } else {
            expect(find.byType(PrimaryActionBlock), findsOneWidget);
          }
        }

        // Scroll slowly down to the end in small 10 dp steps.
        for (double y = 0; y <= initialMaxExtent; y += 10) {
          await checkAtOffset(y);
        }
        await checkAtOffset(initialMaxExtent);

        // Last subject is always visible and tappable at the bottom.
        final lastLabel = 'Matière ${count.toString().padLeft(2, '0')}';
        expect(find.text(lastLabel).hitTestable(), findsOneWidget);

        if (count <= 8) {
          // List too short to scroll giant word completely off screen.
          expect(wasCollapsed, isFalse);
          expect(transitions, 0);
        } else {
          expect(wasCollapsed, isTrue);
          expect(transitions, 1);
        }

        // Scroll slowly back up to 0 in small 10 dp steps.
        for (double y = initialMaxExtent; y >= 0; y -= 10) {
          await checkAtOffset(y);
        }
        await checkAtOffset(0);

        expect(wasCollapsed, isFalse);
        expect(transitions, count <= 8 ? 0 : 2);
        await app.close(tester);
      },
    );
  }

  testWidgets(
    '1280x800 with 5 subjects and 2 generations: posters fit, words stay unbroken, 5th options reachable',
    (tester) async {
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final runningGate = Completer<AiResponse>();
      var firstCall = true;
      final app = TestApp(
        ask: (_) {
          if (firstCall) {
            firstCall = false;
            return Future.error(const AiException(AiErrorKind.network));
          }
          return runningGate.future;
        },
      );
      final s1 = await app.subjects.addSubject('Analyse réelle');
      final s2 = await app.subjects.addSubject('Architecture des ordinateurs');
      await app.subjects.addSubject('Probabilités');
      await app.subjects.addSubject('Programmation');
      await app.subjects.addSubject('Topologie générale');

      final errGen = await app.generations.addGeneration(
        subjectId: s1,
        files: [AiFile(AiFileType.jpeg, Uint8List(1))],
      );
      await app.generator.run(errGen);

      await app.open(tester, Routes.courses);
      final runGen = await app.generations.addGeneration(
        subjectId: s2,
        files: [AiFile(AiFileType.jpeg, Uint8List(1))],
      );
      final work = app.generator.run(runGen);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      // Every poster stays completely inside the 800 dp window height.
      for (final poster in find.byType(SubjectPoster).evaluate()) {
        final box = poster.renderObject! as RenderBox;
        final bottom = box.localToGlobal(Offset(0, box.size.height)).dy;
        expect(bottom, lessThanOrEqualTo(800.5));
      }

      // "Programmation" stays on a single line (height < 1.8x single line).
      final progRect = tester.getRect(find.text('Programmation'));
      expect(progRect.bottom, lessThanOrEqualTo(800.5));
      expect(progRect.height, lessThan(45));

      // The 5th poster's Options button is reachable right away.
      final fifthOptions = find.descendant(
        of: find.byType(SubjectPoster).at(4),
        matching: find.byTooltip('Options'),
      );
      expect(fifthOptions.hitTestable(), findsOneWidget);

      runningGate.complete(const AiResponse(text: '# Ok', model: 'test'));
      await work;
      await app.close(tester);
    },
  );

  testWidgets(
    '320x568 @ 200% with running generation stacks indicator above full-width text',
    (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final runningGate = Completer<AiResponse>();
      final app = TestApp(ask: (_) => runningGate.future);
      final s1 = await app.subjects.addSubject('Algèbre linéaire');
      await app.open(tester, Routes.courses);

      final runGen = await app.generations.addGeneration(
        subjectId: s1,
        files: [AiFile(AiFileType.jpeg, Uint8List(1))],
      );
      final work = app.generator.run(runGen);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      final ringRect = tester.getRect(find.byType(StatusRing));
      final labelRect = tester.getRect(find.text('Cours en préparation'));
      // Stacked vertically so the label gets the full width (280 dp).
      expect(labelRect.top, greaterThanOrEqualTo(ringRect.bottom));
      expect(labelRect.width, greaterThanOrEqualTo(240));

      runningGate.complete(const AiResponse(text: '# Ok', model: 'test'));
      await work;
      await app.close(tester);
    },
  );

  testWidgets('200 %: the words of a subject are not cut', (tester) async {
    await _useOutfit(tester);
    _setLargeText(tester, const Size(360, 640));
    final app = TestApp();
    const name = 'Structures algébriques';
    await app.subjects.addSubject(name);
    await app.open(tester, Routes.courses);
    final text = tester.renderObject<RenderParagraph>(find.text(name));
    expect(text.didExceedMaxLines, isFalse);
    // Two lines: one per word.
    final lines = {
      for (var i = 0; i < name.length; i++)
        text.getOffsetForCaret(TextPosition(offset: i), Rect.zero).dy.round(),
    };
    expect(lines, hasLength(2));
    await app.close(tester);
  });

  for (final height in [500.0, 600.0, 680.0, 800.0]) {
    testWidgets('200 %, wide, unfinished courses: scrolls ($height)', (
      tester,
    ) async {
      await _useOutfit(tester);
      _setLargeText(tester, Size(1280, height));
      final app = TestApp();
      final id = await app.subjects.addSubject('Structures algébriques');
      for (var i = 0; i < 2; i++) {
        await app.db
            .into(app.db.generations)
            .insert(
              GenerationsCompanion.insert(
                subjectId: id,
                files: const [],
                createdAt: DateTime.utc(2026),
                errorKind: const Value(AiErrorKind.network),
              ),
            );
      }
      await app.open(tester, Routes.courses);
      expect(tester.takeException(), isNull);
      await tester.scrollUntilVisible(
        find.text('Nouveau cours'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nouveau cours'));
      await tester.pumpAndSettle();
      expect(find.text('Envoyer'), findsOneWidget);
      await app.close(tester);
    });
  }
}

class _FakeSubjectRepository implements SubjectRepository {
  _FakeSubjectRepository(this._stream);

  final Stream<List<Subject>> _stream;

  @override
  Stream<SubjectTree> watchTree() => _stream.map(SubjectTree.new);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void _setLargeText(WidgetTester tester, Size size) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = 2;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// The real font: the one of the tests has much wider letters.
Future<void> _useOutfit(WidgetTester tester) => tester.runAsync(() async {
  final font = FontLoader('Outfit');
  for (final weight in [400, 500, 600]) {
    final bytes = File('assets/fonts/Outfit-$weight.ttf').readAsBytesSync();
    font.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await font.load();
});

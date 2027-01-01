import 'dart:async';

import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/cards/cards_screen.dart';
import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/collapsed_bar.dart';
import 'package:big_brain/ui/core/design/expandable_subject_band.dart';
import 'package:big_brain/ui/core/design/giant_word.dart';
import 'package:big_brain/ui/core/design/poster_message.dart';
import 'package:big_brain/ui/core/design/status_line.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('loading and error states follow DESIGN.md', (tester) async {
    final subjectsController = StreamController<List<Subject>>();
    final coursesController = StreamController<List<CourseSummary>>();
    addTearDown(subjectsController.close);
    addTearDown(coursesController.close);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SubjectRepository>.value(
            value: _FakeSubjectRepo(subjectsController.stream),
          ),
          Provider<CourseRepository>.value(
            value: _FakeCourseRepo(coursesController.stream),
          ),
        ],
        child: MaterialApp(theme: lightTheme, home: const CardsScreen()),
      ),
    );

    expect(find.byType(StatusRing), findsOneWidget);

    subjectsController.addError(Exception('db error'));
    await tester.pump();
    expect(find.byType(PosterMessage), findsOneWidget);
    expect(find.text('Impossible de lire les fiches.'), findsOneWidget);
  });

  testWidgets('split title is exposed as one header word and unfolds bands', (
    tester,
  ) async {
    final app = TestApp();
    final s1 = await app.subjects.addSubject('Algèbre linéaire');
    await app.subjects.addSubject('Analyse réelle');
    await app.addCourse(s1, 'Espaces vectoriels', count: 2);
    await app.open(tester, Routes.cards);

    final semantics = tester.getSemantics(find.bySemanticsLabel('Fiches'));
    expect(semantics.label, 'Fiches');
    expect(semantics.flagsCollection.isHeader, isTrue);

    expect(find.text('Réviser tout'), findsOneWidget);
    expect(find.text('Réviser ce dossier'), findsNothing);

    await tester.tap(find.text('Algèbre linéaire'));
    await tester.pumpAndSettle();
    expect(find.text('Réviser ce dossier'), findsOneWidget);
    expect(find.text('Toutes les fiches du dossier'), findsOneWidget);
    expect(find.text('Espaces vectoriels'), findsOneWidget);

    // Tapping again collapses the band.
    await tester.tap(find.text('Algèbre linéaire'));
    await tester.pumpAndSettle();
    expect(find.text('Réviser ce dossier'), findsNothing);
    await app.close(tester);
  });

  testWidgets('scrolling past giant word and action collapses to 64 dp bar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final app = TestApp();
    for (var i = 1; i <= 12; i++) {
      await app.subjects.addSubject('Matière ${i.toString().padLeft(2, '0')}');
    }
    await app.open(tester, Routes.cards);

    expect(find.byType(CollapsedBar), findsNothing);
    expect(find.byType(CompactActionSquare), findsNothing);

    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    final initialMax = scrollable.position.maxScrollExtent;
    scrollable.position.jumpTo(initialMax);
    await tester.pumpAndSettle();

    expect(scrollable.position.maxScrollExtent, initialMax);
    expect(find.byType(CollapsedBar), findsOneWidget);
    expect(find.byType(CompactActionSquare), findsOneWidget);
    expect(find.text('Matière 12').hitTestable(), findsOneWidget);
    await app.close(tester);
  });

  for (final (label, size, textScale, brightness) in [
    ('320x568 @ 200% light', const Size(320, 568), 2.0, Brightness.light),
    ('320x568 @ 200% dark', const Size(320, 568), 2.0, Brightness.dark),
    ('740x360 landscape', const Size(740, 360), 1.0, Brightness.light),
    ('393x852 phone dark', const Size(393, 852), 1.0, Brightness.dark),
    ('1280x800 wide light', const Size(1280, 800), 1.0, Brightness.light),
    ('1280x800 wide dark', const Size(1280, 800), 1.0, Brightness.dark),
  ]) {
    testWidgets('cards screen fits without overflow: $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final app = TestApp();
      final s1 = await app.subjects.addSubject('Algèbre linéaire');
      await app.subjects.addSubject('Architecture des ordinateurs');
      await app.addCourse(s1, 'Applications linéaires', count: 1);
      await app.open(tester, Routes.cards);

      expect(find.bySemanticsLabel('Fiches'), findsOneWidget);
      expect(find.byType(GiantWord), findsOneWidget);

      await tester.ensureVisible(find.text('Algèbre linéaire'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Algèbre linéaire'));
      await tester.pumpAndSettle();

      if (size.width >= AppSizes.wideBreakpoint) {
        final bandWidth = tester
            .getSize(find.byType(ExpandableSubjectBand).first)
            .width;
        expect(bandWidth, lessThanOrEqualTo(AppSizes.maxReadingWidth + 0.5));
      }
      await app.close(tester);
    });
  }
}

class _FakeSubjectRepo implements SubjectRepository {
  _FakeSubjectRepo(this._stream);

  final Stream<List<Subject>> _stream;

  @override
  Stream<SubjectTree> watchTree() => _stream.map(SubjectTree.new);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeCourseRepo implements CourseRepository {
  _FakeCourseRepo(this._stream);

  final Stream<List<CourseSummary>> _stream;

  @override
  Stream<List<CourseSummary>> watchAllCourses() => _stream;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

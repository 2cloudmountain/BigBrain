import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/domain/models/card.dart' as model;
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/art_panel.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:big_brain/ui/review/review_session_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';

const _grades = ['À revoir', 'Difficile', 'Bien', 'Facile'];

class _BrokenCards extends CardRepository {
  _BrokenCards(super.db);

  @override
  Future<List<model.Card>> getDueCards({
    required DateTime before,
    int? subjectId,
    List<int>? courseIds,
  }) async => throw Exception('Simulated load failure');
}

void _setWindow(WidgetTester tester, Size size, [double textScale = 1]) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

Rect _block(WidgetTester tester, String grade) => tester.getRect(
  find.ancestor(of: find.text(grade), matching: find.byType(FilledButton)),
);

void main() {
  // An overflow fails the test by itself.
  for (final (size, textScale) in [
    (const Size(393, 852), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(740, 360), 1.0),
    (const Size(740, 360), 2.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('grade blocks: glued, and still from one card to the next '
        '(${size.width} x ${size.height}, text x $textScale)', (tester) async {
      _setWindow(tester, size, textScale);
      final app = TestApp();
      final subject = await app.subjects.addSubject('A');
      await app.addCourse(subject, 'C', count: 2);
      await app.open(tester, Routes.review);

      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
      final before = [for (final g in _grades) _block(tester, g)];
      expect(before.last.bottomRight, Offset(size.width, size.height));
      expect(before[0].right, before[1].left);
      for (final block in before) {
        expect(block.size, before.first.size);
        expect(block.height, greaterThanOrEqualTo(100));
      }

      // "Facile" ends the learning steps: this card does not come back.
      await tester.tap(find.text('Facile'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
      expect([for (final g in _grades) _block(tester, g)], before);

      await tester.tap(find.text('Facile'));
      await tester.pumpAndSettle();
      expect(find.text('Session terminée'), findsOneWidget);
      await tester.ensureVisible(find.text('Facile'));
      await tester.pumpAndSettle();
      expect(find.text('Facile').hitTestable(), findsOneWidget);
      await app.close(tester);
    });
  }

  testWidgets('the art is the one of the subject, or number 1 for all', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('A');
    final subject = await app.subjects.addSubject('B');
    await app.addCourse(subject, 'C', count: 1);
    for (final (location, index) in [
      (Routes.review, 1),
      (Routes.reviewSubject(subject), subject),
    ]) {
      await app.open(tester, location);
      final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
      expect(header.artIndex, index);
      expect(header.flatColor, ArtPanel.flatColorFor(index));
    }
    await app.close(tester);
  });

  testWidgets('a loading error is shown full screen', (tester) async {
    _setWindow(tester, const Size(320, 568), 2);
    final app = TestApp();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CardRepository>.value(value: _BrokenCards(app.db)),
          Provider<SettingsRepository>.value(value: SettingsRepository(app.db)),
          Provider<Scheduler>.value(value: const FsrsScheduler()),
        ],
        child: MaterialApp(
          theme: lightTheme,
          home: const ReviewSessionScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Impossible de charger la session de révision.'),
      findsOneWidget,
    );
    expect(find.byType(ArtFrieze), findsOneWidget);
    await app.close(tester);
  });
}

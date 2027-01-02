import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('tapping a subject, then a course, opens the right ones', (
    tester,
  ) async {
    // The id of the subject (2) and the id of its course (3) are different:
    // if the router mixed them up, another screen would open.
    final app = TestApp();
    final analysis = await app.subjects.addSubject('Analyse');
    final topology = await app.subjects.addSubject('Topologie');
    await app.addCourse(analysis, 'Suites');
    await app.addCourse(analysis, 'Séries');
    await app.addCourse(topology, 'Compacité');
    await app.open(tester, Routes.courses);

    await tester.tap(find.text('Topologie'));
    await tester.pumpAndSettle();
    // A subject unfolds in the tab, without another screen.
    expect(find.byType(ColoredHeader), findsNothing);
    expect(find.text('Suites'), findsNothing);

    await tester.tap(find.text('Compacité'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Texte de Compacité'), findsOneWidget);

    await app.close(tester);
  });
}

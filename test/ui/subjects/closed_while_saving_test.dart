import 'dart:async';

import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/pick_field.dart';
import 'package:big_brain/ui/subjects/subject_name_dialog.dart';
import 'package:big_brain/ui/subjects/subject_picker_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

/// The user closes a dialog or the picker while it saves, and the answer comes
/// during the closing animation: the screen under it must stay.
void main() {
  late TestApp app;
  late int folder;
  late Completer<String?> answer;

  // Not in setUp: the answer must come in the simulated time of the test.
  Future<void> prepare() async {
    app = TestApp();
    folder = await app.subjects.addSubject('Analyse');
    answer = Completer();
  }

  testWidgets('dialog of a name', (tester) async {
    await prepare();
    await app.open(tester, Routes.subjectCourses(folder));
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(ColoredHeader)),
        builder: (_) => SubjectNameDialog(
          title: 'Nouveau dossier',
          confirmLabel: 'Créer',
          onConfirm: (_) => answer.future,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer'));
    await tester.pump();
    await tester.tap(find.text('Annuler'));
    await tester.pump();
    answer.complete(null);
    await tester.pumpAndSettle();

    expect(find.byType(SubjectNameDialog), findsNothing);
    expect(find.widgetWithText(ColoredHeader, 'Analyse'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('folder picker', (tester) async {
    await prepare();
    await app.open(tester, Routes.courses);
    unawaited(router.push(Routes.newCourseIn(folder)));
    await tester.pumpAndSettle();
    unawaited(
      SubjectPickerScreen.open(
        tester.element(find.byType(PickField)),
        SubjectPickerScreen(
          title: 'Choisir un dossier',
          confirmLabel: 'Choisir ce dossier',
          confirmIcon: Icons.check,
          artIndex: 0,
          initialId: folder,
          onConfirm: (_) => answer.future,
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Choisir ce dossier'));
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pump();
    answer.complete(null);
    await tester.pumpAndSettle();

    expect(find.byType(SubjectPickerScreen), findsNothing);
    expect(find.byType(PickField), findsOneWidget);
    await app.close(tester);
  });
}

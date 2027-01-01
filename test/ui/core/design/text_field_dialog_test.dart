import 'dart:async';

import 'package:big_brain/ui/core/design/text_field_dialog.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:big_brain/ui/settings/api_key_dialog.dart';
import 'package:big_brain/ui/settings/new_cards_dialog.dart';
import 'package:big_brain/ui/subjects/subject_name_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The dialogs with a text field, over a keyboard.
void main() {
  const error = 'Ce nom existe déjà dans ce dossier. Choisissez-en un autre.';

  final dialogs = <(String, String, Widget Function(List<String> answers))>[
    (
      'name',
      'Renommer',
      (answers) => SubjectNameDialog(
        title: 'Renommer la conversation',
        confirmLabel: 'Renommer',
        initialName: 'Analyse',
        onConfirm: (name) async {
          answers.add(name);
          return error;
        },
      ),
    ),
    (
      'API key',
      'Enregistrer',
      (answers) => ApiKeyDialog(
        onConfirm: (key) async {
          answers.add(key);
          return error;
        },
      ),
    ),
    (
      'new cards',
      'Enregistrer',
      (answers) => NewCardsDialog(
        initialValue: 20,
        onConfirm: (value) async {
          answers.add('$value');
          return error;
        },
      ),
    ),
  ];

  Future<void> open(
    WidgetTester tester,
    Widget dialog, {
    required Size size,
    double textScale = 1,
    Brightness brightness = Brightness.light,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: brightness == Brightness.light ? lightTheme : darkTheme,
        home: const Scaffold(body: Text('Accueil')),
      ),
    );
    unawaited(
      showDialog<void>(
        context: tester.element(find.text('Accueil')),
        builder: (_) => dialog,
      ),
    );
    await tester.pumpAndSettle();
  }

  /// As Android does: a little higher at each frame.
  Future<void> openKeyboard(WidgetTester tester, double height) async {
    for (var i = 1; i <= 8; i++) {
      tester.view.viewInsets = FakeViewPadding(bottom: height * i / 8);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pumpAndSettle();
  }

  for (final (name, confirm, build) in dialogs) {
    for (final (size, keyboards) in [
      (const Size(740, 360), [160.0, 190.0, 220.0]),
      (const Size(640, 360), [160.0, 180.0, 220.0]),
      (const Size(360, 640), [300.0]),
    ]) {
      for (final keyboard in keyboards) {
        testWidgets(
          '$name: ${size.width} x ${size.height}, keyboard $keyboard',
          (tester) async {
            for (final textScale in [1.0, 1.3, 2.0]) {
              for (final brightness in Brightness.values) {
                final reason = 'text x $textScale, ${brightness.name}';
                final answers = <String>[];
                await open(
                  tester,
                  build(answers),
                  size: size,
                  textScale: textScale,
                  brightness: brightness,
                );
                await openKeyboard(tester, keyboard);

                // What can be seen: the part that scrolls, over the keyboard.
                Rect visible() => tester
                    .getRect(
                      find
                          .descendant(
                            of: find.byType(AlertDialog),
                            matching: find.byType(SingleChildScrollView),
                          )
                          .first,
                    )
                    .intersect(
                      Rect.fromLTRB(0, 0, size.width, size.height - keyboard),
                    );
                void expectFieldVisible() {
                  final field = tester.getRect(find.byType(TextField));
                  final room = visible().inflate(0.01); // Rounding.
                  expect(room.expandToInclude(field), room, reason: reason);
                }

                expect(tester.takeException(), isNull, reason: reason);
                expectFieldVisible();
                await tester.enterText(find.byType(TextField), '42');
                await tester.pumpAndSettle();
                expectFieldVisible();

                // The buttons, and the message, after scrolling.
                await tester.ensureVisible(find.text(confirm).last);
                await tester.pumpAndSettle();
                await tester.tap(find.text(confirm).last);
                await tester.pumpAndSettle();
                expect(answers, ['42'], reason: reason);
                expect(find.text(error), findsOneWidget);
                expect(tester.takeException(), isNull, reason: reason);
                await tester.ensureVisible(find.text('Annuler'));
                await tester.pumpAndSettle();
                await tester.tap(find.text('Annuler'));
                await tester.pumpAndSettle();
                expect(find.byType(AlertDialog), findsNothing);
                tester.view.viewInsets = FakeViewPadding.zero;
              }
            }
          },
        );
      }
    }
  }

  for (final size in [
    const Size(360, 800),
    const Size(1280, 800),
    // The buttons scroll, but everything fits.
    const Size(800, 410),
  ]) {
    testWidgets('looks like an AlertDialog when there is room '
        '(${size.width} x ${size.height})', (tester) async {
      const title = 'Renommer le dossier';
      const above = Text('Nom du dossier');
      const field = TextField();
      final actions = [
        TextButton(onPressed: () {}, child: const Text('Annuler')),
        FilledButton(onPressed: () {}, child: const Text('Renommer')),
      ];
      for (final textScale in [1.0, 1.3, if (size.height > 420) 2.0]) {
        final places = [
          for (final dialog in [
            AlertDialog(
              scrollable: true,
              title: const Text(title),
              content: const Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [above, field],
              ),
              actions: actions,
            ),
            TextFieldDialog(
              title: title,
              above: above,
              field: field,
              actions: actions,
            ),
          ])
            await () async {
              await open(tester, dialog, size: size, textScale: textScale);
              final rects = [
                for (final finder in [
                  find.text(title),
                  find.text('Nom du dossier'),
                  find.byType(TextField),
                  find.byType(TextButton),
                  find.byType(FilledButton),
                  find
                      .descendant(
                        of: find.byType(AlertDialog),
                        matching: find.byType(Material),
                      )
                      .first,
                ])
                  tester.getRect(finder),
              ];
              await tester.pumpWidget(const SizedBox());
              return rects;
            }(),
        ];
        for (final (index, rect) in places.first.indexed) {
          expect(
            places.last[index],
            rectMoreOrLessEquals(rect, epsilon: 0.01),
            reason: 'text x $textScale, $index',
          );
        }
      }
    });
  }
}

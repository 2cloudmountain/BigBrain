import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/design/poster_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  for (final (label, size, textScale, brightness) in [
    ('320x568 @ 200% light', const Size(320, 568), 2.0, Brightness.light),
    ('320x568 @ 200% dark', const Size(320, 568), 2.0, Brightness.dark),
    ('740x360 landscape', const Size(740, 360), 1.0, Brightness.light),
    ('393x852 phone dark', const Size(393, 852), 1.0, Brightness.dark),
    ('1280x800 wide light', const Size(1280, 800), 1.0, Brightness.light),
  ]) {
    testWidgets('not found screen uses template F without overflow: $label', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final app = TestApp();
      await app.open(tester, '/nowhere');

      expect(find.byType(PosterMessage), findsOneWidget);
      expect(find.byType(PrimaryActionBlock), findsOneWidget);
      expect(find.text('Page introuvable'), findsOneWidget);
      expect(find.text('Cette page n’existe pas.'), findsOneWidget);

      await tester.tap(find.text('Retour aux matières'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Matières'), findsOneWidget);
      await app.close(tester);
    });
  }
}

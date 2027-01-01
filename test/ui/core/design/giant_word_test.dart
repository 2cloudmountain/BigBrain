import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/giant_word.dart';
import 'package:big_brain/ui/core/design/shape_letters.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<Size> wordSize(
    WidgetTester tester,
    String word, {
    required double width,
    double textScale = 1,
    ThemeData? theme,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(width, 800);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: theme ?? lightTheme,
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: GiantWord(word, isWide: width >= AppSizes.wideBreakpoint),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    return tester.getSize(
      find.descendant(
        of: find.byType(GiantWord),
        matching: find.byType(CustomPaint),
      ),
    );
  }

  test('every letter of the tabs is drawn', () {
    for (final word in GiantWord.tabWords) {
      expect(ShapeLetters.canDraw(word), isTrue, reason: word);
    }
    expect(ShapeLetters.canDraw('Xylophone'), isFalse);
    expect(ShapeLetters.canDraw(''), isFalse);
  });

  for (final width in const [320.0, 360.0, 400.0, 740.0, 1000.0, 1400.0]) {
    testWidgets('words fit and share one size at $width dp', (tester) async {
      for (final textScale in const [1.0, 1.3, 2.0]) {
        final scales = <double>[];
        for (final word in GiantWord.tabWords) {
          final size = await wordSize(
            tester,
            word,
            width: width,
            textScale: textScale,
          );
          expect(
            size.width,
            lessThanOrEqualTo(width - AppSizes.pageMargin * 2 + 0.01),
            reason: word,
          );
          scales.add(size.height / ShapeLetters.bottomOf(word));
        }
        for (final scale in scales) {
          expect(scale, closeTo(scales.first, 0.0001));
        }
      }
    });
  }

  testWidgets('the whole word is one header for screen readers', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await wordSize(tester, 'Dossiers', width: 400, theme: darkTheme);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Dossiers')),
      matchesSemantics(label: 'Dossiers', isHeader: true),
    );
    semantics.dispose();
  });
}

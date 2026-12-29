import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('the square of the collapsed bar says its name to a screen '
      'reader', (tester) async {
    final semantics = tester.ensureSemantics();
    var taps = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Center(
          child: CompactActionSquare(
            icon: Icons.add,
            tooltip: 'Nouveau cours',
            onPressed: () => taps++,
          ),
        ),
      ),
    );

    expect(
      tester.getSemantics(find.byType(CompactActionSquare)),
      isSemantics(
        tooltip: 'Nouveau cours',
        isButton: true,
        hasTapAction: true,
        isEnabled: true,
      ),
    );
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await tester.tap(find.byTooltip('Nouveau cours'));
    expect(taps, 1);
    semantics.dispose();
  });
}

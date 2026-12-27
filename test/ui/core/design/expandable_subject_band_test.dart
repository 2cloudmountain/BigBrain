import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:big_brain/ui/core/design/expandable_subject_band.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('opens and closes at once when the phone asks for no animation', (
    tester,
  ) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: ExpandableSubjectBand(
              name: 'Algèbre',
              flatColor: AppColors.blue,
              artIndex: 1,
              choices: [
                BandChoice(
                  icon: Icons.style_outlined,
                  label: 'Parcourir',
                  onTap: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final band = find.byType(ExpandableSubjectBand);
    final closedHeight = tester.getSize(band).height;

    await tester.tap(find.text('Algèbre'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Parcourir'), findsOneWidget);
    expect(tester.getSize(band).height, greaterThan(closedHeight));

    await tester.tap(find.text('Algèbre'));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('Parcourir'), findsNothing);
    expect(tester.getSize(band).height, closedHeight);
  });
}

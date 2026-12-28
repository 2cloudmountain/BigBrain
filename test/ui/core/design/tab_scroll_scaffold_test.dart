import 'package:big_brain/ui/core/design/collapsed_bar.dart';
import 'package:big_brain/ui/core/design/tab_scroll_scaffold.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('folding a band under the collapsed bar brings the giant word '
      'back', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    // Only this part is rebuilt, like the inside of a band: the scaffold does
    // not know that its list has become shorter.
    final contentHeight = ValueNotifier<double>(2000);
    addTearDown(contentHeight.dispose);

    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: TabScrollScaffold(
            title: 'Fiches',
            leftPart: 'Fi',
            rightPart: 'ches',
            slivers: [
              SliverToBoxAdapter(
                child: ValueListenableBuilder(
                  valueListenable: contentHeight,
                  builder: (_, height, _) => SizedBox(height: height),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(find.byType(CollapsedBar), findsOneWidget);

    // Still a little longer than the screen, but less than the giant word.
    contentHeight.value = 804;
    await tester.pumpAndSettle();
    final position = tester
        .state<ScrollableState>(find.byType(Scrollable))
        .position;
    expect(position.maxScrollExtent, greaterThan(0));
    expect(find.byType(CollapsedBar), findsNothing);
  });
}

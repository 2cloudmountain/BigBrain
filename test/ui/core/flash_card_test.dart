import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:big_brain/domain/models/card.dart' as model;
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/ui/core/flash_card.dart';
import 'package:big_brain/ui/core/markdown/math_builder.dart';
import 'package:big_brain/ui/core/theme.dart';

model.Card _makeCard({
  int id = 1,
  CardType type = CardType.memorize,
  String context = 'Groupes – noyau',
  String front = 'Quelle est la définition du noyau ?',
  String back = 'Ensemble des éléments envoyés sur le neutre.',
  CardFlag flag = CardFlag.none,
}) {
  return model.Card(
    id: id,
    courseId: 1,
    type: type,
    context: context,
    front: front,
    back: back,
    flag: flag,
    suspended: false,
    reviewState: ReviewState(
      repetitions: 0,
      intervalDays: 0,
      easeFactor: 2.5,
      dueAt: DateTime.utc(2026, 12, 21),
    ),
  );
}

Future<void> _pumpCard(
  WidgetTester tester,
  model.Card card, {
  ThemeData? theme,
}) {
  return tester.pumpWidget(
    MaterialApp(
      theme: theme ?? lightTheme,
      home: Scaffold(body: FlashCard(card: card)),
    ),
  );
}

void main() {
  testWidgets(
    'front shows memorize badge, context and front text, not the back',
    (WidgetTester tester) async {
      await _pumpCard(tester, _makeCard(type: CardType.memorize));

      expect(find.text('PAR CŒUR'), findsOneWidget);
      expect(find.text('COMPRÉHENSION'), findsNothing);
      expect(find.text('Groupes – noyau'), findsOneWidget);
      expect(
        find.textContaining('Quelle est la définition', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsNothing,
      );
    },
  );

  testWidgets('understand card shows COMPRÉHENSION badge', (
    WidgetTester tester,
  ) async {
    await _pumpCard(tester, _makeCard(type: CardType.understand));

    expect(find.text('COMPRÉHENSION'), findsOneWidget);
    expect(find.text('PAR CŒUR'), findsNothing);
  });

  testWidgets('tapping flips to the back and tapping again returns to front', (
    WidgetTester tester,
  ) async {
    await _pumpCard(tester, _makeCard());

    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();

    expect(find.text('PAR CŒUR'), findsOneWidget);
    expect(find.text('Groupes – noyau'), findsOneWidget);
    expect(
      find.textContaining('Ensemble des éléments', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Quelle est la définition', findRichText: true),
      findsNothing,
    );

    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();

    expect(
      find.textContaining('Quelle est la définition', findRichText: true),
      findsOneWidget,
    );
    expect(
      find.textContaining('Ensemble des éléments', findRichText: true),
      findsNothing,
    );
  });

  testWidgets('flag text is shown only on the back for extra and uncertain', (
    WidgetTester tester,
  ) async {
    // CardFlag.none: no flag text on front or back.
    await _pumpCard(tester, _makeCard(id: 1, flag: CardFlag.none));
    expect(find.text('Complément ajouté'), findsNothing);
    expect(find.text('Lecture incertaine'), findsNothing);
    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();
    expect(find.text('Complément ajouté'), findsNothing);
    expect(find.text('Lecture incertaine'), findsNothing);

    // CardFlag.extra: hidden on front, shown on back.
    await _pumpCard(tester, _makeCard(id: 2, flag: CardFlag.extra));
    await tester.pumpAndSettle();
    expect(find.text('Complément ajouté'), findsNothing);
    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();
    expect(find.text('Complément ajouté'), findsOneWidget);
    expect(find.text('Lecture incertaine'), findsNothing);

    // CardFlag.uncertain: hidden on front, shown on back.
    await _pumpCard(tester, _makeCard(id: 3, flag: CardFlag.uncertain));
    await tester.pumpAndSettle();
    expect(find.text('Lecture incertaine'), findsNothing);
    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();
    expect(find.text('Lecture incertaine'), findsOneWidget);
    expect(find.text('Complément ajouté'), findsNothing);
  });

  testWidgets('resets to front when given a different card id', (
    WidgetTester tester,
  ) async {
    await _pumpCard(tester, _makeCard(id: 1, front: 'Question 1', back: 'R1'));
    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();
    expect(find.textContaining('R1', findRichText: true), findsOneWidget);

    await _pumpCard(tester, _makeCard(id: 2, front: 'Question 2', back: 'R2'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Question 2', findRichText: true),
      findsOneWidget,
    );
    expect(find.textContaining('R2', findRichText: true), findsNothing);
  });

  for (final (name, theme) in [('light', lightTheme), ('dark', darkTheme)]) {
    testWidgets('renders LaTeX formulas without error ($name theme)', (
      WidgetTester tester,
    ) async {
      await _pumpCard(
        tester,
        _makeCard(
          front: r'Soit $\varphi : G \to H$.',
          back: r'$$\operatorname{Ker} \varphi = \lbrace e_G \rbrace$$',
        ),
        theme: theme,
      );

      expect(find.byType(Math), findsWidgets);
      expect(find.byType(MathError), findsNothing);

      await tester.tap(find.byType(FlashCard));
      await tester.pumpAndSettle();

      expect(find.byType(Math), findsWidgets);
      expect(find.byType(MathError), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  group('controlled mode', () {
    testWidgets('displays the side chosen by showBack and calls onTap without '
        'flipping on its own', (WidgetTester tester) async {
      var taps = 0;
      var showBack = false;
      late StateSetter rebuildParent;

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                rebuildParent = setState;
                return FlashCard(
                  card: _makeCard(),
                  showBack: showBack,
                  onTap: () => taps++,
                );
              },
            ),
          ),
        ),
      );

      // Front is shown; tapping notifies onTap but does not flip by itself.
      expect(
        find.textContaining('Quelle est la définition', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Touchez pour retourner'), findsOneWidget);

      await tester.tap(find.byType(FlashCard));
      await tester.pumpAndSettle();

      expect(taps, 1);
      expect(
        find.textContaining('Quelle est la définition', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsNothing,
      );

      // Parent flips showBack to true: AnimatedSwitcher transitions to back.
      rebuildParent(() => showBack = true);
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Quelle est la définition', findRichText: true),
        findsNothing,
      );
    });

    testWidgets('hides tap hint when onTap is null in controlled mode', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(body: FlashCard(card: _makeCard(), showBack: true)),
        ),
      );

      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Touchez pour revoir la question'), findsNothing);
      expect(find.text('Touchez pour retourner'), findsNothing);
    });
  });
}

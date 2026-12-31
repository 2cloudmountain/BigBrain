import 'package:flutter/semantics.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:big_brain/domain/models/card.dart' as model;
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/ui/core/card_options_menu.dart';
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
  bool suspended = false,
  int lapses = 0,
}) {
  return model.Card(
    id: id,
    courseId: 1,
    type: type,
    context: context,
    front: front,
    back: back,
    flag: flag,
    suspended: suspended,
    reviewState: ReviewState(dueAt: DateTime.utc(2026, 12, 21)),
    lapses: lapses,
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

  testWidgets('method card shows MÉTHODE badge, one line per idea', (
    WidgetTester tester,
  ) async {
    final card = _makeCard(type: CardType.method);
    await _pumpCard(
      tester,
      card.copyWith(back: '**Déclic :** a\n**Méthode :** (1) b ; (2) c'),
    );
    expect(find.text('MÉTHODE'), findsOneWidget);
    expect(find.text('COMPRÉHENSION'), findsNothing);

    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();
    expect(find.text('MÉTHODE'), findsOneWidget);
    expect(
      find.textContaining(
        RegExp(r'Déclic : a\s*\n\s*Méthode : \(1\) b ; \(2\) c'),
        findRichText: true,
      ),
      findsOneWidget,
    );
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

  group('menu and suspended badge', () {
    for (final (name, theme) in [('light', lightTheme), ('dark', darkTheme)]) {
      testWidgets('shows Suspendue label when suspended ($name theme)', (
        WidgetTester tester,
      ) async {
        await _pumpCard(tester, _makeCard(suspended: true), theme: theme);
        expect(find.text('Suspendue'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('shows Souvent oubliée from 8 lapses, on both sides and with '
        'Suspendue', (WidgetTester tester) async {
      await _pumpCard(tester, _makeCard(lapses: 7));
      expect(find.text('Souvent oubliée'), findsNothing);

      await _pumpCard(tester, _makeCard(lapses: 8, suspended: true));
      expect(find.text('Souvent oubliée'), findsOneWidget);
      expect(find.text('Suspendue'), findsOneWidget);
      await tester.tap(find.byType(FlashCard));
      await tester.pumpAndSettle();
      expect(find.text('Souvent oubliée'), findsOneWidget);
    });

    testWidgets(
      'hides Suspendue and menu when not suspended and menu is null',
      (WidgetTester tester) async {
        await _pumpCard(tester, _makeCard());
        expect(find.text('Suspendue'), findsNothing);
        expect(find.byTooltip('Options'), findsNothing);
      },
    );

    testWidgets('a screen reader finds no nameless button around the menu', (
      WidgetTester tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: FlashCard(
              card: _makeCard(),
              menu: CardOptionsMenu(
                isSuspended: false,
                onEdit: () {},
                onToggleSuspended: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );

      // The slot of the menu catches the taps, but it does nothing.
      final slot = find
          .ancestor(
            of: find.byType(CardOptionsMenu),
            matching: find.byType(GestureDetector),
          )
          .first;
      expect(
        find.semantics.byPredicate((node) {
          final data = node.getSemanticsData();
          return data.hasAction(SemanticsAction.tap) &&
              node.rect.size == tester.getSize(slot) &&
              data.label.isEmpty &&
              data.tooltip.isEmpty;
        }),
        findsNothing,
      );
      semantics.dispose();
    });

    testWidgets('opening the menu does not flip the card', (
      WidgetTester tester,
    ) async {
      var toggleCalls = 0;
      var deleteCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: FlashCard(
              card: _makeCard(),
              menu: CardOptionsMenu(
                isSuspended: false,
                onEdit: () {},
                onToggleSuspended: () => toggleCalls++,
                onDelete: () => deleteCalls++,
              ),
            ),
          ),
        ),
      );

      // Front is shown initially.
      expect(
        find.textContaining('Quelle est la définition', findRichText: true),
        findsOneWidget,
      );

      // Tap Options: menu opens, card stays on the front.
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();

      expect(find.text('Suspendre'), findsOneWidget);
      expect(find.text('Supprimer'), findsOneWidget);
      expect(
        find.textContaining('Quelle est la définition', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsNothing,
      );

      await tester.tap(find.text('Suspendre'));
      await tester.pumpAndSettle();
      expect(toggleCalls, 1);
      expect(deleteCalls, 0);
      expect(
        find.textContaining('Quelle est la définition', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('flipping state survives a change of suspended', (
      WidgetTester tester,
    ) async {
      var suspended = false;
      late StateSetter rebuild;

      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return FlashCard(card: _makeCard(suspended: suspended));
              },
            ),
          ),
        ),
      );

      // Flip to the back.
      await tester.tap(find.byType(FlashCard));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsOneWidget,
      );

      // Mark suspended: back stays displayed and Suspendue appears.
      rebuild(() => suspended = true);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Suspendue'), findsOneWidget);

      // Reactivate: back still displayed and Suspendue disappears.
      rebuild(() => suspended = false);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Ensemble des éléments', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Suspendue'), findsNothing);
    });
  });

  testWidgets('touching the title of a foldable callout opens it without '
      'flipping the card; touching its body flips', (tester) async {
    await _pumpCard(
      tester,
      _makeCard(front: '> [!tip]- Indice\n> Le corps.', back: 'La réponse.'),
    );
    Finder text(String text) => find.textContaining(text, findRichText: true);

    await tester.tap(text('Indice'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(text('Le corps.'), findsOneWidget);
    expect(text('La réponse.'), findsNothing);

    await tester.tap(text('Le corps.'));
    await tester.pumpAndSettle();
    expect(text('La réponse.'), findsOneWidget);
  });

  testWidgets('a card with an opened callout still comes back on its question '
      'after a swipe', (tester) async {
    final controller = PageController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: PageView.builder(
            controller: controller,
            itemCount: 5,
            itemBuilder: (context, index) => FlashCard(
              key: ValueKey(index),
              card: _makeCard(
                id: index,
                front: 'Question $index',
                back: '> [!tip]- Détail\n> Le corps.',
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Question 0'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Détail'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(find.text('Le corps.'), findsOneWidget);

    controller.jumpToPage(4);
    await tester.pumpAndSettle();
    controller.jumpToPage(0);
    await tester.pumpAndSettle();
    expect(find.text('Question 0'), findsOneWidget);
    expect(find.text('Le corps.'), findsNothing);
  });
}

import 'dart:async';

import 'package:big_brain/ui/settings/api_key_dialog.dart';
import 'package:big_brain/ui/settings/new_cards_dialog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The user closes a dialog while it saves, and the answer comes during the
/// closing animation: the screen under it must stay.
void main() {
  for (final (name, build) in [
    (
      'API key',
      (Future<String?> answer) => ApiKeyDialog(onConfirm: (_) => answer),
    ),
    (
      'new cards per day',
      (Future<String?> answer) =>
          NewCardsDialog(initialValue: 20, onConfirm: (_) => answer),
    ),
  ]) {
    testWidgets(name, (tester) async {
      final answer = Completer<String?>();
      await tester.pumpWidget(const MaterialApp(home: Text('Accueil')));
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('Réglages')),
              ),
            ),
      );
      await tester.pumpAndSettle();
      unawaited(
        showDialog<void>(
          context: tester.element(find.text('Réglages')),
          builder: (_) => build(answer.future),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Enregistrer'));
      await tester.pump();
      await tester.tap(find.text('Annuler'));
      await tester.pump();
      answer.complete(null);
      await tester.pumpAndSettle();

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text('Réglages'), findsOneWidget);
    });
  }
}

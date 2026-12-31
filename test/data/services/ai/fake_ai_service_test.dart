import 'dart:convert';

import 'package:big_brain/data/services/ai/fake_ai_service.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/generation/ai_answers.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fake = FakeAiService(
    loadAsset: rootBundle.loadString,
    delay: Duration.zero,
  );
  Future<String> answer(
    AiTask task, [
    DocumentKind kind = DocumentKind.course,
  ]) async =>
      (await fake.ask(AiRequest(task: task, kind: kind, instructions: '')))
          .text;

  test('answers with the examples, in the format of the prompts', () async {
    expect(await answer(AiTask.course), startsWith('# '));
    expect(jsonDecode(await answer(AiTask.review)), {'fixes': isEmpty});
    final cards = jsonDecode(await answer(AiTask.cards)) as Map;
    expect(CardDraft.listFromJson(jsonEncode(cards['cards'])), isNotEmpty);
  });

  for (final kind in [DocumentKind.exam, DocumentKind.exercises]) {
    test(
      '${kind.name}: a correction and cards as the prompts want them',
      () async {
        final text = await answer(AiTask.course, kind);
        // Each statement comes before its hidden solution.
        final exercises = text.split('\n## Exercice ').skip(1);
        expect(exercises, isNotEmpty);
        for (final exercise in exercises) {
          expect('> [!success]- Correction'.allMatches(exercise), hasLength(1));
          expect(exercise.split('> [!success]-').first, contains('\n\n'));
        }
        expect(jsonDecode(await answer(AiTask.review, kind)), {
          'fixes': isEmpty,
        });

        final (:cards, :ignored) = readCards(await answer(AiTask.cards, kind));
        expect(ignored, 0);
        expect(cards, hasLength(greaterThan(1)));
        for (final card in cards) {
          expect(card.type, CardType.method);
          final lines = card.back.split('\n');
          expect(lines.length, lessThanOrEqualTo(6));
          expect(lines.first, startsWith('**Déclic :**'));
          expect(lines[1], startsWith('**Idée clé :**'));
          expect(lines[2], startsWith('**Méthode :**'));
          expect(lines.last, startsWith('**Source :**'));
        }
      },
    );
  }
}

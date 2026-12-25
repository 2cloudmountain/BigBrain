import 'dart:convert';

import 'package:big_brain/data/services/ai/fake_ai_service.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final fake = FakeAiService(
    loadAsset: rootBundle.loadString,
    delay: Duration.zero,
  );
  Future<String> answer(AiTask task) async =>
      (await fake.ask(AiRequest(task: task, instructions: ''))).text;

  test('answers with the examples, in the format of the prompts', () async {
    expect(await answer(AiTask.course), startsWith('# '));
    expect(jsonDecode(await answer(AiTask.review)), {'fixes': isEmpty});
    final cards = jsonDecode(await answer(AiTask.cards)) as Map;
    expect(CardDraft.listFromJson(jsonEncode(cards['cards'])), isNotEmpty);
  });
}

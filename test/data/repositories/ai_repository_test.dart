import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/domain/models/ai_provider.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../helpers/test_ai.dart';

void main() {
  const request = AiRequest(task: AiTask.course, instructions: 'x', text: 'y');
  Future<http.Response> server(http.Request _) async =>
      http.Response(claudeStream(['real']), 200);

  test('the real AI by default, the fake one if chosen', () async {
    final ai = testAiRepository(
      onSend: server,
      saved: {'claude_api_key': testKey},
    );
    expect(await ai.getProvider(), AiProvider.claude);
    expect((await ai.ask(request)).text, 'real');

    await ai.setProvider(AiProvider.fake);
    expect((await ai.ask(request)).model, 'fake');
  });

  test('outside debug mode, a choice saved earlier is ignored', () async {
    final ai = testAiRepository(
      onSend: server,
      saved: {'claude_api_key': testKey, 'ai_provider': 'fake'},
      canChooseProvider: false,
    );
    expect(await ai.getProvider(), AiProvider.claude);
    expect((await ai.ask(request)).text, 'real');
  });

  test('an unknown saved provider falls back to the default', () async {
    final ai = testAiRepository(saved: {'ai_provider': 'other'});
    expect(await ai.getProvider(), AiProvider.claude);
  });

  test('the key: saved without spaces around, shown by its end', () async {
    final ai = testAiRepository(onSend: server);
    expect(await ai.getClaudeKeyEnding(), isNull);

    await ai.saveClaudeKey('  $testKey\n');
    expect(await ai.getClaudeKeyEnding(), 'WXYZ');
    await ai.testClaudeKey(); // Well formed: the call is made.

    await ai.deleteClaudeKey();
    expect(await ai.getClaudeKeyEnding(), isNull);
  });

  test('a malformed key is refused and the old one is kept', () async {
    final ai = testAiRepository(saved: {'claude_api_key': testKey});
    await expectLater(
      ai.saveClaudeKey('hello'),
      throwsA(isA<MalformedKeyException>()),
    );
    expect(await ai.getClaudeKeyEnding(), 'WXYZ');
  });

  test('the chat follows the same choice as the courses', () async {
    final ai = testAiRepository();
    expect((await ai.getChatService()).provider, AiProvider.claude);
    await ai.setProvider(AiProvider.fake);
    expect((await ai.getChatService()).provider, AiProvider.fake);
    final released = testAiRepository(
      canChooseProvider: false,
      saved: {'ai_provider': 'fake'},
    );
    expect((await released.getChatService()).provider, AiProvider.claude);
  });
}

import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/domain/models/ai_choice.dart';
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
      choice: AiChoice.none,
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
      choice: AiChoice.none,
      saved: {'ai_provider': 'fake'},
    );
    expect((await released.getChatService()).provider, AiProvider.claude);
  });

  test('AiChoice: a trial only if asked for, and never in release', () {
    AiChoice of(String mode, {required bool trial}) => AiChoice.of(
      isRelease: mode == 'release',
      isDebug: mode == 'debug',
      isTrialRequested: trial,
    );
    expect(of('debug', trial: false), AiChoice.debug);
    expect(of('profile', trial: false), AiChoice.none);
    expect(of('release', trial: false), AiChoice.none);
    expect(of('debug', trial: true), AiChoice.trial);
    expect(of('profile', trial: true), AiChoice.trial);
    expect(of('release', trial: true), AiChoice.none);
    // The tests, and any build without the define.
    expect(requestedTrial, isFalse);
  });

  test('trial: the fake AI at first, whatever was chosen before; the real one '
      'if the user turns it on', () async {
    final ai = testAiRepository(
      onSend: server,
      saved: {'claude_api_key': testKey, 'ai_provider': 'claude'},
      choice: AiChoice.trial,
    );
    expect(ai.canChooseProvider, isTrue);
    expect((await ai.ask(request)).model, 'fake');
    expect((await ai.getChatService()).provider, AiProvider.fake);
    expect(await ai.mustTellAnswersAreInvented(), isTrue);

    await ai.setProvider(AiProvider.claude);
    expect((await ai.ask(request)).text, 'real');
    expect(await ai.mustTellAnswersAreInvented(), isFalse);
  });

  test('outside a trial, nothing says that the answers are invented', () async {
    for (final choice in [AiChoice.debug, AiChoice.none]) {
      final ai = testAiRepository(
        choice: choice,
        saved: {'ai_provider': 'fake', 'trial_ai_provider': 'fake'},
      );
      expect(await ai.mustTellAnswersAreInvented(), isFalse);
    }
  });
}

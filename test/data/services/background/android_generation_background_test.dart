import 'package:big_brain/data/services/background/android_generation_background.dart';
import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/domain/models/generation.dart';
import 'package:big_brain/ui/generation/generation_step_label.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = AndroidGenerationBackground.channel;

  late List<MethodCall> calls;
  late AndroidGenerationBackground background;

  /// What the Android side answers.
  late Object? Function(MethodCall call) answer;

  setUp(() {
    calls = [];
    answer = (_) => null;
    background = AndroidGenerationBackground(stepLabel: generationStepLabel);
    messenger.setMockMethodCallHandler(channel, (call) async {
      calls.add(call);
      return answer(call);
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  /// Android says that a notification was tapped.
  Future<void> sendTapped() => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(const MethodCall('tapped')),
    (_) {},
  );

  test('progress: start, several, end', () async {
    await background.showProgress({4: GenerationStep.review});
    await background.showProgress({
      4: GenerationStep.review,
      5: GenerationStep.course,
    });
    await background.showProgress({});
    expect(
      [for (final call in calls) call.method],
      ['showProgress', 'showProgress', 'hideProgress'],
    );
    expect(calls[0].arguments, {
      'title': 'Cours en préparation',
      'text': 'Relecture',
      'generationId': 4,
    });
    expect(calls[1].arguments, {
      'title': '2 cours en préparation',
      'text': null,
      'generationId': null,
    });
  });

  test('corrections have their own words', () async {
    await background.showProgress({4: GenerationStep.course}, corrections: {4});
    await background.showProgress(
      {4: GenerationStep.course, 5: GenerationStep.review},
      corrections: {4, 5},
    );
    await background.showProgress(
      {4: GenerationStep.course, 5: GenerationStep.review},
      corrections: {4},
    );
    await background.showReady(4, title: 'TD 2', isCorrection: true);
    await background.showFailure(4, isCorrection: true);
    expect(
      [for (final call in calls) call.arguments['title']],
      [
        'Corrigé en préparation',
        '2 corrigés en préparation',
        '2 préparations en cours',
        'Corrigé prêt',
        'Corrigé à reprendre',
      ],
    );
    expect(calls.first.arguments['text'], 'Rédaction du corrigé');
  });

  test('an outcome is removed by its generation', () async {
    await background.hideOutcome(4);
    expect(calls.single.method, 'hideOutcome');
    expect(calls.single.arguments, {'generationId': 4});
  });

  test('the end: ready opens the course, a failure does not', () async {
    await background.showReady(4, title: 'Suites');
    await background.showFailure(5);
    expect(calls[0].arguments, {
      'generationId': 4,
      'title': 'Cours prêt',
      'text': 'Suites',
      'opensCourse': true,
    });
    expect(calls[1].arguments['generationId'], 5);
    expect(calls[1].arguments['opensCourse'], isFalse);
  });

  test('an error of Android, or no Android at all, is ignored', () async {
    answer = (_) => throw PlatformException(code: 'native');
    await background.showProgress({4: GenerationStep.course});
    expect(await background.takePermissionQuestion(), isFalse);
    await background.requestPermission();

    messenger.setMockMethodCallHandler(channel, null);
    await background.showReady(4, title: 'Suites');
    await background.showProgress({});
  });

  test('taps: the one that opened the app, then the next ones', () async {
    Object? pending = {'target': 'course', 'generationId': 4};
    answer = (_) {
      final tap = pending;
      pending = null;
      return tap;
    };
    final taps = <GenerationTap>[];
    final subscription = background.taps.listen(taps.add);
    await pumpEventQueue();
    expect(taps, [(target: GenerationTapTarget.course, generationId: 4)]);

    pending = {'target': 'progress', 'generationId': 5};
    await sendTapped();
    await pumpEventQueue();
    expect(taps.last, (target: GenerationTapTarget.progress, generationId: 5));

    // Not ours.
    for (final wrong in [
      {'target': 'settings', 'generationId': 5},
      {'target': 'course', 'generationId': 'abc'},
      {'target': 'course'},
      null,
    ]) {
      pending = wrong;
      await sendTapped();
      await pumpEventQueue();
    }
    expect(taps, hasLength(2));
    await subscription.cancel();
  });
}

import 'package:big_brain/domain/generation/ai_cost.dart';
import 'package:big_brain/domain/models/ai_call.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/ui/generation/usage_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AiCall call(String model, int input, int output) => AiCall(
    task: AiTask.course,
    model: model,
    inputTokens: input,
    outputTokens: output,
    duration: const Duration(seconds: 40),
  );

  test('input and output have their own price', () {
    final calls = [
      call('claude-sonnet-5-6', 1000000, 0),
      call('claude-sonnet-5-6', 0, 100000),
    ];
    expect(costInDollars(calls), closeTo(3, 1e-9));
    expect(totalDuration(calls), const Duration(seconds: 80));
  });

  test('the fake AI is free, an unknown model has no price', () {
    expect(costInDollars([call('fake', 10, 10)]), 0);
    expect(
      costInDollars([call('claude-sonnet-5-6', 10, 10), call('new', 1, 1)]),
      isNull,
    );
  });

  test('texts', () {
    expect(costText(0.1404), '0,140 \$');
    expect(costText(null), 'coût inconnu');
    expect(durationText(const Duration(seconds: 45)), '45 s');
    expect(durationText(const Duration(minutes: 2, seconds: 5)), '2 min 05 s');
  });
}

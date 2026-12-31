import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/ui/chat/chat_texts.dart';
import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('costs: exact, estimated, unknown; never 0 in place of unknown', () {
    const exact = AiUsage(model: 'claude-sonnet-5-6', outputTokens: 4100);
    const unknown = AiUsage(model: 'new', outputTokens: 100);
    const free = AiUsage(model: 'fake', outputTokens: 100);
    final estimated = exact.withEstimatedOutput(1000);
    expect(chatCostText([]), isNull);
    expect(chatCostText([exact]), '0,041\u00A0\$');
    expect(chatCostText([free]), '0,000\u00A0\$');
    expect(chatCostText([exact, estimated]), 'environ 0,051\u00A0\$');
    expect(chatCostText([unknown]), 'coût inconnu');
    expect(chatCostText([exact, unknown]), 'au moins 0,041\u00A0\$');
    expect(chatCostText([estimated, unknown]), 'au moins 0,010\u00A0\$');
  });

  test('dates', () {
    final now = DateTime(2027, 1, 1, 0, 30);
    for (final (date, text) in [
      (DateTime(2027, 1, 1, 0, 1), 'Aujourd’hui'),
      (DateTime(2026, 12, 31, 0, 1), 'Hier'),
      (DateTime(2026, 12, 28), '28 décembre 2026'),
    ]) {
      expect(conversationDateText(date.toUtc(), now), text);
    }
    expect(
      conversationDateText(DateTime(2027, 8, 1), DateTime(2027, 9, 3)),
      '1er août',
    );
  });

  test('the block of a question: readable, and exactly line over paper', () {
    for (final colors in [AppColors.light, AppColors.dark]) {
      final a = colors.ink.computeLuminance() + 0.05;
      final b = colors.question.computeLuminance() + 0.05;
      expect(a > b ? a / b : b / a, greaterThan(7));
    }
    expect(AppColors.light.question, AppColors.light.page);
    final dark = AppColors.dark;
    final blended = dark.line.withValues(alpha: 1);
    for (final (channel, over, under) in [
      (dark.question.r, blended.r, dark.paper.r),
      (dark.question.g, blended.g, dark.paper.g),
      (dark.question.b, blended.b, dark.paper.b),
    ]) {
      expect(
        channel,
        closeTo(over * dark.line.a + under * (1 - dark.line.a), 1 / 255),
      );
    }
  });
}

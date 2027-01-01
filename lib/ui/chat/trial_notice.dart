import 'package:material_ui/material_ui.dart';

import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import 'chat_texts.dart';

/// Says that the answers are invented. In a free trial only.
class TrialNotice extends StatelessWidget {
  const TrialNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.page,
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.pageMargin,
          vertical: AppSizes.spaceS,
        ),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            inventedAnswersText,
            style: AppText.small.copyWith(color: colors.ink),
          ),
        ),
      ),
    );
  }
}

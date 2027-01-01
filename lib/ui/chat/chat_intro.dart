import 'package:material_ui/material_ui.dart';

import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';

/// What to do with the chat, while there is nothing to read: in the Tchat tab
/// without conversations, and in a new conversation.
class ChatIntro extends StatelessWidget {
  const ChatIntro({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.pageMargin,
        vertical: AppSizes.spaceXl,
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Posez une question sur vos cours, ou envoyez la photo d’un '
                'exercice.',
                style: AppText.heading.copyWith(color: colors.ink),
              ),
              const SizedBox(height: AppSizes.spaceM),
              Text(
                'L’IA cherche dans vos cours, vos TD et vos annales. Elle ne '
                'modifie rien dans l’app.',
                style: AppText.body.copyWith(color: colors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

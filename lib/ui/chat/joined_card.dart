import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/conversation.dart';
import '../../routing/router.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/reading_row.dart';
import '../core/document_kind_name.dart';
import '../core/markdown/math_markdown.dart';
import 'conversation_entries.dart';

/// What will leave with the first question of a conversation started from a
/// card. Nothing is sent yet.
class JoinedCard extends StatelessWidget {
  const JoinedCard({super.key, required this.card, required this.course});

  final AttachedCard card;
  final DocumentLink course;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final secondary = AppText.small.copyWith(color: colors.inkSoft);
    final courseId = course.courseId;
    final kind = course.kind;
    final hairline = ColoredBox(
      color: colors.line,
      child: const SizedBox(height: AppSizes.hairline),
    );
    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.pageMargin,
                AppSizes.spaceL,
                AppSizes.pageMargin,
                AppSizes.spaceS,
              ),
              child: Semantics(
                header: true,
                child: Text('Joints à votre question', style: secondary),
              ),
            ),
            hairline,
            // Not a ReadingRow: a card has formulas.
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.pageMargin,
                vertical: AppSizes.spaceM,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  MathMarkdown(card.front, baseStyle: AppText.strong),
                  const SizedBox(height: AppSizes.spaceXs),
                  Text('Fiche', style: secondary),
                ],
              ),
            ),
            hairline,
            ReadingRow(
              title: course.title,
              subtitle: courseId == null
                  ? 'Supprimé'
                  : [
                      if (kind != null) documentKindName(kind),
                      ?course.subject,
                    ].join(', '),
              showBottomHairline: true,
              onTap: courseId == null
                  ? null
                  : () => context.push(Routes.document(courseId)),
              trailing: courseId == null
                  ? null
                  : const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}

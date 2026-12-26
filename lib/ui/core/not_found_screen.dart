import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../routing/router.dart';
import 'design/action_block.dart';
import 'design/app_colors.dart';
import 'design/app_text.dart';
import 'design/poster_message.dart';

/// Shown by the router when an address matches no screen, or when its
/// number (subject, course) is not valid. Without it, go_router would show
/// its own page, in English.
///
/// Follows template F ("Bilan ou message plein écran") in DESIGN.md with the
/// error frieze (0-1) and a full-width bottom action block.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  static const List<int> _friezeIndices = [0, 1];

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Scaffold(
      backgroundColor: colors.page,
      body: Column(
        children: [
          Expanded(
            child: PosterMessage(
              message: 'Page introuvable',
              artIndices: _friezeIndices,
              child: Text(
                'Cette page n’existe pas.',
                style: AppText.heading.copyWith(color: colors.inkSoft),
              ),
            ),
          ),
          PrimaryActionBlock(
            label: 'Retour aux matières',
            trailing: const Icon(Icons.arrow_back),
            isBottomOfScreen: true,
            onPressed: () => context.go(Routes.courses),
          ),
        ],
      ),
    );
  }
}

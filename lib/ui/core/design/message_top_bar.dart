import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Row above the frieze of a full-screen message, on an opened screen: back,
/// name of the screen, actions. Give it to `PosterMessage.topTrailing`.
class MessageTopBar extends StatelessWidget {
  const MessageTopBar({
    super.key,
    required this.title,
    this.actions = const [],
  });

  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final titleScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: AppSizes.maxDisplayTextScale);

    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.headerTopBarHeight),
      child: Row(
        children: [
          if (canPop) const BackButton(),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(
                left: canPop ? AppSizes.spaceS : AppSizes.pageMargin,
                right: AppSizes.spaceS,
              ),
              child: Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textHeightBehavior: AppText.wholeLetters,
                  textScaler: titleScaler,
                  style: AppText.bar.copyWith(color: AppColors.of(context).ink),
                ),
              ),
            ),
          ),
          ...actions,
        ],
      ),
    );
  }
}

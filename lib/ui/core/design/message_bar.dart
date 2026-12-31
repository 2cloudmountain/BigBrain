import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'action_block.dart';
import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// The bar at the bottom of a conversation: the question being written, and the
/// button that sends it (DESIGN.md section 7, "Barre de message").
///
/// The text belongs to [controller]: it stays when the bar is replaced or
/// drawn elsewhere.
class MessageBar extends StatelessWidget {
  const MessageBar({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.maxHeight,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// null while the question is being saved.
  final VoidCallback? onSend;

  /// A longer text scrolls inside the bar.
  final double maxHeight;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final style = AppText.body.copyWith(color: colors.ink);
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;
    final padding = math.max(
      AppSizes.spaceS,
      (AppSizes.messageBarHeight - lineHeight) / 2,
    );
    final minHeight = lineHeight + padding * 2;

    return ListenableBuilder(
      listenable: Listenable.merge([controller, focusNode]),
      builder: (context, _) {
        final canSend = onSend != null && controller.text.trim().isNotEmpty;
        return DecoratedBox(
          // In front: the bar does not move when the line gets thicker.
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: Border(
              top: focusNode.hasFocus
                  ? const BorderSide(
                      color: AppColors.blue,
                      width: AppSizes.fieldUnderlineFocused,
                    )
                  : BorderSide(
                      color: colors.ink,
                      width: AppSizes.fieldUnderline,
                    ),
            ),
          ),
          child: ColoredBox(
            color: colors.paper,
            child: SafeArea(
              top: false,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: math.max(minHeight, maxHeight),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        focusNode: focusNode,
                        maxLines: null,
                        keyboardType: TextInputType.multiline,
                        textCapitalization: TextCapitalization.sentences,
                        style: style,
                        decoration: InputDecoration(
                          hintText: 'Votre question',
                          hintStyle: style.copyWith(color: colors.inkSoft),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.fromLTRB(
                            AppSizes.pageMargin,
                            padding,
                            AppSizes.spaceS,
                            padding,
                          ),
                        ),
                      ),
                    ),
                    CompactActionSquare(
                      icon: Icons.arrow_upward,
                      tooltip: 'Envoyer',
                      onPressed: canSend ? onSend : null,
                      dimension: AppSizes.messageBarHeight,
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

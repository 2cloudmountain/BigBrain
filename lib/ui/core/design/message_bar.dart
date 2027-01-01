import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../tap_guard.dart';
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
    this.onStop,
    this.hasPhotos = false,
    this.above,
    this.leading,
  });

  final TextEditingController controller;
  final FocusNode focusNode;

  /// null while the question is being saved.
  final VoidCallback? onSend;

  /// Not null while the AI answers: its square then replaces the arrow. The
  /// text stays, and can be written meanwhile.
  final VoidCallback? onStop;

  /// True if there is something to send even without text.
  final bool hasPhotos;

  /// Inside the bar, over the text: the photos that will be sent.
  final Widget? above;

  /// A button on the left of the text.
  final Widget? leading;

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
        final canSend =
            onSend != null && (hasPhotos || controller.text.trim().isNotEmpty);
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
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ?above,
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxHeight: math.max(minHeight, maxHeight),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (leading case final leading?)
                          SizedBox(
                            width: AppSizes.messageBarLeadingWidth,
                            height: AppSizes.messageBarHeight,
                            child: Center(child: leading),
                          ),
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
                                leading == null
                                    ? AppSizes.pageMargin
                                    : AppSizes.spaceNone,
                                padding,
                                AppSizes.spaceS,
                                padding,
                              ),
                            ),
                          ),
                        ),
                        // The second tap of a double tap on the arrow must not
                        // stop the answer. And a tap on the square just after
                        // the end must not send what is being written.
                        TapGuard(
                          restartOn: onStop != null,
                          child: CompactActionSquare(
                            icon: onStop != null
                                ? Icons.stop
                                : Icons.arrow_upward,
                            tooltip: onStop != null ? 'Arrêter' : 'Envoyer',
                            onPressed: onStop ?? (canSend ? onSend : null),
                            dimension: AppSizes.messageBarHeight,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

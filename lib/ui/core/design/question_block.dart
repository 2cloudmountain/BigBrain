import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// A question of the user in a conversation: a neutral block that touches the
/// right edge (DESIGN.md section 7, "Bloc de question"). The same for all the
/// questions.
///
/// A long question is cut after 6 lines, with a button to show all of it.
class QuestionBlock extends StatefulWidget {
  const QuestionBlock(this.text, {super.key});

  final String text;

  @override
  State<QuestionBlock> createState() => _QuestionBlockState();
}

class _QuestionBlockState extends State<QuestionBlock>
    with AutomaticKeepAliveClientMixin {
  bool _isExpanded = false;

  /// An open question stays open once it has left the screen.
  @override
  bool get wantKeepAlive => _isExpanded;

  void _toggle() {
    setState(() => _isExpanded = !_isExpanded);
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Needed by AutomaticKeepAliveClientMixin.
    final colors = AppColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final style = AppText.body.copyWith(
      color: colors.ink,
      fontWeight: FontWeight.w500,
    );
    final isLarge = scaler.scale(1) > AppSizes.maxDisplayTextScale;

    return Padding(
      padding: EdgeInsets.only(
        left: isLarge ? AppSizes.spaceL : AppSizes.questionIndent,
      ),
      child: Align(
        alignment: Alignment.centerRight,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: ColoredBox(
            color: colors.question,
            child: SizedBox(
              width: double.infinity,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final painter =
                      TextPainter(
                        text: TextSpan(text: widget.text, style: style),
                        maxLines: AppSizes.questionMaxLines,
                        textDirection: Directionality.of(context),
                        textScaler: scaler,
                      )..layout(
                        maxWidth: constraints.maxWidth - AppSizes.spaceL * 2,
                      );
                  final isLong = painter.didExceedMaxLines;
                  painter.dispose();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          AppSizes.spaceL,
                          AppSizes.spaceM,
                          AppSizes.spaceL,
                          isLong ? AppSizes.spaceNone : AppSizes.spaceM,
                        ),
                        child: Semantics(
                          label: 'Votre question',
                          child: Text(
                            widget.text,
                            style: style,
                            maxLines: _isExpanded
                                ? null
                                : AppSizes.questionMaxLines,
                            overflow: _isExpanded
                                ? TextOverflow.clip
                                : TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      if (isLong) _buildToggle(colors),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToggle(AppColors colors) {
    // One single element for the screen reader.
    return MergeSemantics(
      child: Semantics(
        expanded: _isExpanded,
        child: TextButton(
          onPressed: _toggle,
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.spaceL,
              vertical: AppSizes.spaceS,
            ),
          ),
          child: Row(
            children: [
              Expanded(child: Text(_isExpanded ? 'Réduire' : 'Tout afficher')),
              const SizedBox(width: AppSizes.spaceS),
              Icon(
                _isExpanded ? Icons.expand_less : Icons.expand_more,
                size: AppSizes.iconSize,
                color: colors.ink,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

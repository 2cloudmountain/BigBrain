import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../design/app_colors.dart';
import '../design/app_sizes.dart';
import '../design/app_text.dart';
import 'callout_syntax.dart';
import 'callout_type.dart';
import 'math_markdown.dart';

/// Turns each callout node (made by CalloutSyntax) into a Callout widget.
class CalloutBuilder extends MarkdownElementBuilder {
  /// A callout is a block (like a paragraph), not a piece of a line of text.
  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final title = element.attributes[calloutTitleAttribute]!;
    final type = CalloutType.fromName(
      element.attributes[calloutTypeAttribute]!,
    );
    final body = element.attributes[calloutBodyAttribute]!;
    final fold = CalloutFold.fromSign(
      element.attributes[calloutFoldAttribute]!,
    );
    return Callout(type: type, title: title, body: body, fold: fold);
  }
}

/// Vertical bar color of each callout type (DESIGN.md section 7: "Encadré dans
/// un cours").
Color _barColor(CalloutType type, AppColors colors) {
  return switch (type) {
    CalloutType.info || CalloutType.abstract => AppColors.blue,
    CalloutType.important || CalloutType.warning => AppColors.coral,
    CalloutType.tip || CalloutType.question => AppColors.apricot,
    CalloutType.note || CalloutType.success => colors.ink,
  };
}

/// The icon of each type.
IconData _icon(CalloutType type) {
  return switch (type) {
    CalloutType.info => Icons.info_outline,
    CalloutType.important => Icons.priority_high_outlined,
    CalloutType.tip => Icons.lightbulb_outline,
    CalloutType.note => Icons.sticky_note_2_outlined,
    CalloutType.warning => Icons.warning_amber_outlined,
    CalloutType.question => Icons.help_outline,
    CalloutType.success => Icons.check_circle_outline,
    CalloutType.abstract => Icons.circle_outlined,
  };
}

/// Course callout: 8 dp vertical bar on the left, no background, 14 dp inner
/// margin, title in [AppText.strong] with outlined icon, then optional body
/// (DESIGN.md section 7).
///
/// With a [fold] sign, touching the title opens or closes the body ("Encadré
/// repliable"). Open or closed is remembered by this widget only: leaving the
/// screen forgets it.
class Callout extends StatefulWidget {
  const Callout({
    super.key,
    required this.type,
    required this.title,
    required this.body,
    this.fold = CalloutFold.none,
  });

  final CalloutType type;

  /// May contain formulas ($...$).
  final String title;

  /// Markdown text, with formulas.
  final String body;

  /// Whether the callout can be folded, and its state at first.
  final CalloutFold fold;

  @override
  State<Callout> createState() => _CalloutState();
}

class _CalloutState extends State<Callout> with AutomaticKeepAliveClientMixin {
  late bool _expanded;

  /// True once the body has been shown. The body of a closed callout is not
  /// built before; afterwards it stays, hidden, so that a callout inside it
  /// is found again as it was left.
  late bool _bodyBuilt;

  bool _isFocused = false;

  /// False too for a body made of empty ">" lines.
  bool get _hasBody => widget.body.trim().isNotEmpty;

  /// A callout with only its first line has nothing to open.
  bool get _isFoldable => widget.fold != CalloutFold.none && _hasBody;

  bool get _expandedAtFirst => widget.fold != CalloutFold.closed;

  /// The course reader destroys the blocks far from the visible part. One
  /// whose callout was opened or closed by hand is kept: otherwise it would
  /// come back in its first state, with another height, and the text would
  /// jump.
  @override
  bool get wantKeepAlive => _expanded != _expandedAtFirst;

  @override
  void initState() {
    // Before super: the mixin reads wantKeepAlive there.
    _resetFold();
    super.initState();
  }

  @override
  void didUpdateWidget(Callout oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another text drawn at the same place: it is not the same callout.
    if (oldWidget.type != widget.type ||
        oldWidget.title != widget.title ||
        oldWidget.body != widget.body ||
        oldWidget.fold != widget.fold) {
      _resetFold();
      updateKeepAlive();
    }
  }

  void _resetFold() {
    _expanded = _expandedAtFirst;
    _bodyBuilt = _expanded;
  }

  void _toggle() {
    setState(() {
      _expanded = !_expanded;
      _bodyBuilt = true;
    });
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context); // Needed by AutomaticKeepAliveClientMixin.
    final colors = AppColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceS),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(
              color: _barColor(widget.type, colors),
              width: AppSizes.spaceS,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceXs),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_isFoldable) ...[
                _buildFoldableTitle(context, colors),
                _buildFoldableBody(context),
              ] else ...[
                _buildTitle(colors),
                if (_hasBody) _buildBody(),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The icon and the title, then [trailing] if there is one.
  Widget _buildTitle(AppColors colors, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.spaceM),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(_icon(widget.type), color: colors.ink, size: AppSizes.iconSize),
          const SizedBox(width: AppSizes.spaceS),
          // Expanded: the title takes the width left by the icon.
          // Without it, the Row gives it an unlimited width, and the
          // Markdown cannot know where to go to the next line (crash).
          Expanded(
            child: MathMarkdown(
              widget.title,
              baseStyle: AppText.strong.copyWith(color: colors.ink),
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSizes.spaceS),
            trailing,
          ],
        ],
      ),
    );
  }

  Widget _buildBody() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.spaceM,
        AppSizes.spaceS,
        AppSizes.spaceM,
        AppSizes.spaceNone,
      ),
      child: MathMarkdown(widget.body),
    );
  }

  /// The whole title line is the button. Inside a flash card, it takes the
  /// tap: the card only turns when touched elsewhere.
  Widget _buildFoldableTitle(BuildContext context, AppColors colors) {
    // One single element for the screen reader: the title, "button" and
    // "expanded" or "collapsed".
    return MergeSemantics(
      child: Semantics(
        button: true,
        expanded: _expanded,
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: _toggle,
            onFocusChange: (focused) => setState(() => _isFocused = focused),
            overlayColor: WidgetStateProperty.resolveWith(
              (states) => states.contains(WidgetState.pressed)
                  ? colors.pressedVeil
                  : Colors.transparent,
            ),
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: BoxDecoration(
                border: _isFocused
                    ? Border.all(
                        color: colors.ink,
                        width: AppSizes.focusOutline,
                      )
                    : null,
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.minTouchTarget,
                ),
                child: Align(
                  alignment: Alignment.centerLeft,
                  heightFactor: 1,
                  // A link in the title would take the tap for itself.
                  child: IgnorePointer(
                    child: _buildTitle(
                      colors,
                      trailing: AnimatedRotation(
                        turns: _expanded ? 0.5 : 0,
                        duration: _motionDuration(context),
                        curve: AppSizes.motionCurve,
                        child: Icon(
                          Icons.expand_more,
                          color: colors.ink,
                          size: AppSizes.iconSize,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFoldableBody(BuildContext context) {
    final body = _bodyBuilt
        ? Visibility(
            visible: _expanded,
            maintainState: true,
            child: _buildBody(),
          )
        : const SizedBox.shrink();
    // Full width even when closed, so that only the height moves.
    return SizedBox(
      width: double.infinity,
      // AnimatedSize crashes when its duration is zero.
      child: MediaQuery.disableAnimationsOf(context)
          ? body
          : AnimatedSize(
              duration: AppSizes.motionDuration,
              curve: AppSizes.motionCurve,
              alignment: Alignment.topCenter,
              child: body,
            ),
    );
  }

  Duration _motionDuration(BuildContext context) {
    return MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSizes.motionDuration;
  }
}

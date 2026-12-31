import 'package:material_ui/material_ui.dart';

import '../../domain/models/card.dart' as model;
import '../../domain/models/card_flag.dart';
import '../../domain/models/card_type.dart';
import '../../domain/scheduling/leech.dart';
import 'design/app_colors.dart';
import 'design/app_sizes.dart';
import 'design/app_text.dart';
import 'markdown/math_markdown.dart';

/// Reusable flashcard widget, used by Browse mode and review sessions.
///
/// It has no card shape: the text alone on the paper (DESIGN.md section 7,
/// "Fiche"). It fills the space it is given and scrolls when it is too long.
///
/// It receives a [model.Card] directly rather than an id, so it never talks
/// to the database.
///
/// Two modes:
/// - Self-managed ([showBack] is null, used by Browse): tapping anywhere on
///   the card flips between the question (front) and the answer (back).
/// - Controlled ([showBack] is non-null, used by review sessions): the parent
///   decides which side is shown, and tapping only calls [onTap].
class FlashCard extends StatefulWidget {
  const FlashCard({
    super.key,
    required this.card,
    this.showBack,
    this.onTap,
    this.menu,
  });

  /// The card to display.
  final model.Card card;

  /// Side to display in controlled mode, or null to let this widget manage
  /// its own flip state.
  final bool? showBack;

  /// Called on tap in controlled mode (when [showBack] is non-null).
  /// Ignored in self-managed mode.
  final VoidCallback? onTap;

  /// Optional menu widget placed at the top right of the card, on the badge
  /// row. Tapping it does not flip the card.
  final Widget? menu;

  @override
  State<FlashCard> createState() => _FlashCardState();
}

class _FlashCardState extends State<FlashCard> {
  bool _showBack = false;
  bool _isFocused = false;

  @override
  void didUpdateWidget(covariant FlashCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Reset to the question side when this widget is reused for another card.
    if (oldWidget.card.id != widget.card.id) {
      _showBack = false;
    }
  }

  void _flip() {
    setState(() {
      _showBack = !_showBack;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isControlled = widget.showBack != null;
    final showBack = isControlled ? widget.showBack! : _showBack;
    final onTap = isControlled ? widget.onTap : _flip;

    final colors = AppColors.of(context);

    // A callout opened by hand asks the list around it to keep it. In Browse,
    // that would keep the whole card of a page, on its answer side: a card
    // swiped away always comes back on its question.
    return NotificationListener<KeepAliveNotification>(
      onNotification: (_) => true,
      child: _buildCard(colors, showBack: showBack, onTap: onTap),
    );
  }

  Widget _buildCard(
    AppColors colors, {
    required bool showBack,
    required VoidCallback? onTap,
  }) {
    return Material(
      color: colors.paper,
      child: InkWell(
        onTap: onTap,
        onFocusChange: (focused) => setState(() => _isFocused = focused),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: _isFocused
                ? Border.all(color: colors.ink, width: AppSizes.focusOutline)
                : null,
          ),
          child: AnimatedSwitcher(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppSizes.motionDuration,
            switchInCurve: AppSizes.motionCurve,
            switchOutCurve: AppSizes.motionCurve.flipped,
            // The ValueKey depends on showBack: when the side changes, the key
            // changes too, which tells AnimatedSwitcher to run the transition.
            // Updating card.suspended keeps the same key, so the flip state is
            // preserved.
            child: _CardSide(
              key: ValueKey(showBack),
              card: widget.card,
              showBack: showBack,
              canTap: onTap != null,
              menu: widget.menu,
            ),
          ),
        ),
      ),
    );
  }
}

/// One side (front or back) of a [FlashCard].
class _CardSide extends StatelessWidget {
  const _CardSide({
    super.key,
    required this.card,
    required this.showBack,
    required this.canTap,
    this.menu,
  });

  final model.Card card;
  final bool showBack;
  final bool canTap;
  final Widget? menu;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final flagText = _flagLabel(card.flag);
    final secondary = AppText.small.copyWith(color: colors.inkSoft);

    final header = Row(
      children: [
        Expanded(
          child: Wrap(
            spacing: AppSizes.spaceM,
            runSpacing: AppSizes.spaceXs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              // One long word: made smaller rather than cut (large text).
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  _typeLabel(card.type),
                  style: AppText.tag.copyWith(color: colors.ink),
                ),
              ),
              if (card.suspended)
                const _CardMark(Icons.pause_circle_outline, 'Suspendue'),
              if (isLeech(card.lapses))
                const _CardMark(Icons.flag_outlined, 'Souvent oubliée'),
            ],
          ),
        ),
        if (menu != null)
          // Catch taps on the menu slot even when the menu is disabled
          // so tapping it never leaks through to the card's InkWell.
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            // Nothing to do here for a screen reader.
            excludeFromSemantics: true,
            onTap: () {},
            child: menu!,
          ),
      ],
    );

    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (card.context.isNotEmpty) ...[
          const SizedBox(height: AppSizes.spaceXs),
          Text(card.context, style: secondary),
        ],
        const SizedBox(height: AppSizes.spaceL),
        // Bigger and airier than in a course.
        MathMarkdown(
          showBack ? card.back : card.front,
          baseStyle: AppText.reading,
        ),
        if (showBack && flagText != null) ...[
          const SizedBox(height: AppSizes.spaceL),
          Text(
            flagText,
            style: secondary.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
      ],
    );

    // Always the same widgets, whatever the height: under a header that
    // scrolls away, the height changes during the gesture, and replacing the
    // scroll view would stop it.
    return LayoutBuilder(
      builder: (context, constraints) => SizedBox.expand(
        child: SingleChildScrollView(
          // A new scroll view when the screen around it changes the way it
          // scrolls (phone turned): the position of one cannot be given to the
          // other. The card itself keeps its side.
          key: ObjectKey(PrimaryScrollController.maybeOf(context)),
          child: Align(
            alignment: Alignment.topLeft,
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: constraints.maxHeight,
                maxWidth: AppSizes.maxReadingWidth + 2 * AppSizes.cardMargin,
              ),
              // At least as high as the screen, so the hint is at the bottom
              // under a short text, and after the text when it is long.
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: EdgeInsets.only(
                          left: AppSizes.cardMargin,
                          top: menu == null ? AppSizes.spaceL : AppSizes.spaceS,
                          // The menu button has its own space around its icon.
                          right: menu == null
                              ? AppSizes.cardMargin
                              : AppSizes.spaceS,
                        ),
                        child: header,
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSizes.cardMargin,
                        ),
                        child: text,
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSizes.cardMargin,
                      AppSizes.spaceXl,
                      AppSizes.cardMargin,
                      AppSizes.spaceL,
                    ),
                    child: canTap
                        ? Text(
                            showBack
                                ? 'Touchez pour revoir la question'
                                : 'Touchez pour retourner',
                            textAlign: TextAlign.center,
                            style: secondary,
                          )
                        : null,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  static String _typeLabel(CardType type) {
    return switch (type) {
      CardType.memorize => 'PAR CŒUR',
      CardType.understand => 'COMPRÉHENSION',
      CardType.method => 'MÉTHODE',
    };
  }

  /// Note shown at the bottom of the back side, or null for [CardFlag.none].
  static String? _flagLabel(CardFlag flag) {
    return switch (flag) {
      CardFlag.none => null,
      CardFlag.extra => 'Complément ajouté',
      CardFlag.uncertain => 'Lecture incertaine',
    };
  }
}

/// Mark of a card (suspended, always forgotten): an icon and a few words, next
/// to the type of the card.
class _CardMark extends StatelessWidget {
  const _CardMark(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: AppSizes.iconSize, color: colors.ink),
        const SizedBox(width: AppSizes.spaceXs),
        Flexible(
          child: Text(
            label,
            style: AppText.labelActive.copyWith(color: colors.ink),
          ),
        ),
      ],
    );
  }
}

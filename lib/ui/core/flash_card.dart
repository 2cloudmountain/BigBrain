import 'package:material_ui/material_ui.dart';

import '../../domain/models/card.dart' as model;
import '../../domain/models/card_flag.dart';
import '../../domain/models/card_type.dart';
import 'markdown/math_markdown.dart';

/// Reusable flashcard widget, used by Browse mode and review sessions.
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
  const FlashCard({super.key, required this.card, this.showBack, this.onTap});

  /// The card to display.
  final model.Card card;

  /// Side to display in controlled mode, or null to let this widget manage
  /// its own flip state.
  final bool? showBack;

  /// Called on tap in controlled mode (when [showBack] is non-null).
  /// Ignored in self-managed mode.
  final VoidCallback? onTap;

  @override
  State<FlashCard> createState() => _FlashCardState();
}

class _FlashCardState extends State<FlashCard> {
  bool _showBack = false;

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

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.97, end: 1).animate(animation),
              child: child,
            ),
          ),
          // The ValueKey depends on showBack: when the side changes, the key
          // changes too, which tells AnimatedSwitcher to run the transition.
          child: _CardSide(
            key: ValueKey(showBack),
            card: widget.card,
            showBack: showBack,
            canTap: onTap != null,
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
  });

  final model.Card card;
  final bool showBack;
  final bool canTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final flagText = _flagLabel(card.flag);

    return SizedBox.expand(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: _TypeBadge(type: card.type),
            ),
            if (card.context.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                card.context,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 16),
            // MathMarkdown does not scroll by itself: SingleChildScrollView
            // lets long questions or answers scroll inside the card.
            Expanded(
              child: SingleChildScrollView(
                child: MathMarkdown(showBack ? card.back : card.front),
              ),
            ),
            if (showBack && flagText != null) ...[
              const SizedBox(height: 12),
              Text(
                flagText,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ],
            if (canTap) ...[
              const SizedBox(height: 12),
              Text(
                showBack
                    ? 'Touchez pour revoir la question'
                    : 'Touchez pour retourner',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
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

/// Colored pill showing the card's [CardType] ("PAR CŒUR" or "COMPRÉHENSION").
class _TypeBadge extends StatelessWidget {
  const _TypeBadge({required this.type});

  final CardType type;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (label, background, foreground) = switch (type) {
      CardType.memorize => (
        'PAR CŒUR',
        colors.primaryContainer,
        colors.onPrimaryContainer,
      ),
      CardType.understand => (
        'COMPRÉHENSION',
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
    };

    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: foreground,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
      ),
    );
  }
}

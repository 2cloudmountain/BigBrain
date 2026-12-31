import 'card_draft.dart';
import 'card_flag.dart';
import 'card_type.dart';
import 'review_state.dart';

/// A card saved in the database, with its review state.
///
/// Careful: Flutter also has a widget named Card. In a file that uses both,
/// import this one with a prefix:
///   import '../../domain/models/card.dart' as model;
class Card {
  const Card({
    required this.id,
    required this.courseId,
    required this.type,
    required this.context,
    required this.front,
    required this.back,
    required this.flag,
    required this.suspended,
    required this.reviewState,
    this.lapses = 0,
  });

  final int id;

  /// Id of the course the card comes from.
  final int courseId;

  final CardType type;

  /// Short location in the course, e.g. "Groupes – noyau".
  final String context;

  /// Question side, Markdown + LaTeX.
  final String front;

  /// Answer side, Markdown + LaTeX.
  final String back;

  final CardFlag flag;

  /// A suspended card is kept but never reviewed.
  final bool suspended;

  final ReviewState reviewState;

  /// How many times the card was forgotten once known (see isLapse). Counted
  /// from the review history, not saved with the card.
  final int lapses;

  /// The same card with the text, type and flag of [content]. Its review state
  /// does not change.
  Card withContent(CardDraft content) => copyWith(
    type: content.type,
    context: content.context,
    front: content.front,
    back: content.back,
    flag: content.flag,
  );

  /// Returns a new [Card] with only the given fields replaced.
  ///
  /// Any parameter left null keeps its current value.
  Card copyWith({
    int? id,
    int? courseId,
    CardType? type,
    String? context,
    String? front,
    String? back,
    CardFlag? flag,
    bool? suspended,
    ReviewState? reviewState,
    int? lapses,
  }) {
    return Card(
      id: id ?? this.id,
      courseId: courseId ?? this.courseId,
      type: type ?? this.type,
      context: context ?? this.context,
      front: front ?? this.front,
      back: back ?? this.back,
      flag: flag ?? this.flag,
      suspended: suspended ?? this.suspended,
      reviewState: reviewState ?? this.reviewState,
      lapses: lapses ?? this.lapses,
    );
  }
}

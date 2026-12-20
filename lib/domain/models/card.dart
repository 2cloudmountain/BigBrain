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
}

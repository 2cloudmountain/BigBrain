import 'card_phase.dart';
import 'memory_state.dart';

/// Current spaced repetition state of one card.
///
/// Immutable: all fields are final. To get an updated state after a review,
/// the scheduler builds a new [ReviewState]. The history of past reviews is
/// not here: it is in the `reviews` table.
class ReviewState {
  /// Without the optional values: the state of a new card.
  const ReviewState({
    this.phase = CardPhase.newCard,
    this.step = 0,
    this.intervalDays = 0,
    this.memory,
    this.lastReviewedAt,
    required this.dueAt,
  });

  final CardPhase phase;

  /// Position in the learning or relearning steps, from 0. Only useful when
  /// [CardPhase.hasSteps] is true.
  final int step;

  /// Days between the last review and the next one. 0 for a card which has
  /// never finished its learning steps.
  final int intervalDays;

  /// null for a new card.
  final MemoryState? memory;

  /// Date (UTC) of the last answer, or null for a new card.
  final DateTime? lastReviewedAt;

  /// Date (UTC) from which the card must be reviewed again. Means nothing for
  /// a new card.
  final DateTime dueAt;

  /// Returns a new [ReviewState] with only the given fields replaced.
  ///
  /// Any parameter left null keeps its current value.
  ReviewState copyWith({
    CardPhase? phase,
    int? step,
    int? intervalDays,
    MemoryState? memory,
    DateTime? lastReviewedAt,
    DateTime? dueAt,
  }) {
    return ReviewState(
      phase: phase ?? this.phase,
      step: step ?? this.step,
      intervalDays: intervalDays ?? this.intervalDays,
      memory: memory ?? this.memory,
      lastReviewedAt: lastReviewedAt ?? this.lastReviewedAt,
      dueAt: dueAt ?? this.dueAt,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is ReviewState &&
            phase == other.phase &&
            step == other.step &&
            intervalDays == other.intervalDays &&
            memory == other.memory &&
            lastReviewedAt == other.lastReviewedAt &&
            dueAt == other.dueAt;
  }

  @override
  int get hashCode =>
      Object.hash(phase, step, intervalDays, memory, lastReviewedAt, dueAt);

  @override
  String toString() {
    return 'ReviewState('
        'phase: ${phase.name}, '
        'step: $step, '
        'intervalDays: $intervalDays, '
        'memory: $memory, '
        'lastReviewedAt: $lastReviewedAt, '
        'dueAt: $dueAt)';
  }
}

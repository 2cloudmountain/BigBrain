/// What FSRS knows about the user's memory of one card.
class MemoryState {
  const MemoryState({required this.stability, required this.difficulty});

  /// Number of days after which the user still has a 90 % chance of
  /// remembering the card.
  final double stability;

  /// From 1 (easy) to 10 (hard): the harder, the slower the stability grows.
  final double difficulty;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is MemoryState &&
          stability == other.stability &&
          difficulty == other.difficulty;

  @override
  int get hashCode => Object.hash(stability, difficulty);

  @override
  String toString() =>
      'MemoryState(stability: $stability, difficulty: $difficulty)';
}

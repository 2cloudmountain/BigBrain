/// Where a card is in its life, as in Anki.
enum CardPhase {
  /// Never answered.
  newCard,

  /// Being learned: comes back after a few minutes, step after step.
  learning,

  /// Known: comes back after one day or more.
  review,

  /// Known, then forgotten: goes through steps in minutes again.
  relearning;

  /// True if the card comes back after minutes and not after days.
  bool get hasSteps => this == learning || this == relearning;
}

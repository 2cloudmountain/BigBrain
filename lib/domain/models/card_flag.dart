/// Note attached to a card by the AI.
enum CardFlag {
  /// Nothing special: the card comes straight from the course.
  none,

  /// The card adds something that is not in the original course.
  extra,

  /// The AI is not sure (hard to read photo, doubtful statement).
  uncertain,
}

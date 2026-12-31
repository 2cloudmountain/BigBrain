/// Kind of card, chosen by the AI when it writes the cards.
///
/// The names are in the databases and in the backups: do not rename them.
enum CardType {
  /// A fact to learn by heart (definition, formula, statement).
  memorize,

  /// A question that checks understanding (why, how, example).
  understand,

  /// A question of an exam or of an exercise sheet: what must make one think
  /// of the method, and its steps. Not the calculations.
  method,
}

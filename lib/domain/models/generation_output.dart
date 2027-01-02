/// What the user wants from the pages sent to the AI.
///
/// The names are saved in the database: do not rename them.
enum GenerationOutput {
  textAndCards,

  /// The course or the correction, without cards. They can be made later.
  textOnly,

  /// Cards made straight from the pages, with a single call: no text is
  /// written, so nothing is proofread either.
  cardsOnly,
}

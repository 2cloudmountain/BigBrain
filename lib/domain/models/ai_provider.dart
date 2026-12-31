/// Who answers the AI requests.
///
/// The names are saved in the database: do not rename them.
enum AiProvider {
  /// The example course and cards of the app: no network, no cost.
  fake,

  /// The Claude API, paid with the user's key.
  claude,
}

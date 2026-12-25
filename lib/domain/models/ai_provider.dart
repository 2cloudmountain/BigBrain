/// Who answers the AI requests.
enum AiProvider {
  /// The example course and cards of the app: no network, no cost.
  fake,

  /// The Claude API, paid with the user's key.
  claude,
}

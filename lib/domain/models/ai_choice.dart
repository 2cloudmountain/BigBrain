/// Whether the user can choose between the real AI and the invented answers.
enum AiChoice {
  /// Always the real AI: the versions for real use.
  none,

  /// Development. The real AI at first: without a key, it only gives an error.
  debug,

  /// A free trial on a phone. The invented answers at first, and the chat says
  /// so: nothing is paid by mistake.
  trial;

  /// The two first parameters are kReleaseMode and kDebugMode.
  /// [isTrialRequested]: see [requestedTrial].
  static AiChoice of({
    required bool isRelease,
    required bool isDebug,
    required bool isTrialRequested,
  }) => isRelease
      ? none
      : isTrialRequested
      ? trial
      : isDebug
      ? debug
      : none;
}

/// flutter build apk --profile --dart-define=FREE_TRIAL=true
///
/// A debug build is too slow to judge the app on a phone.
const requestedTrial = bool.fromEnvironment('FREE_TRIAL');

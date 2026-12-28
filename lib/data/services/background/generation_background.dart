import '../../../domain/models/generation.dart';

/// What a tap on a notification asks to open.
enum GenerationTapTarget {
  /// The progress screen of one generation.
  progress,

  /// The course made by one generation.
  course,

  /// The Courses tab, which lists all the generations in progress.
  courses,
}

/// A tap on a notification. [generationId] means nothing for
/// [GenerationTapTarget.courses].
typedef GenerationTap = ({GenerationTapTarget target, int generationId});

/// Keeps the generations alive when the app leaves the screen, and tells the
/// user how they are going.
///
/// It is only a help: if one of these methods fails, the generation goes on.
/// The rest of the app does not know that Android is behind it.
abstract interface class GenerationBackground {
  /// All the generations at work, with their current step. Empty: nothing is
  /// running any more, the phone can close the app again.
  Future<void> showProgress(Map<int, GenerationStep> running);

  /// Says that the course is ready. Stays until the user taps or removes it,
  /// like [showFailure]. Both replace each other for the same generation.
  Future<void> showReady(int generationId, {required String title});

  /// Says that the generation was stopped by an error.
  Future<void> showFailure(int generationId);

  /// True if the user must be asked for the right to show notifications.
  ///
  /// True only once in the life of the app: the question is not asked again.
  Future<bool> takePermissionQuestion();

  /// Lets the phone ask its question. Ends when the user has answered.
  Future<void> requestPermission();

  /// The taps on the notifications, starting with the one that opened the app,
  /// if any. To listen to once.
  Stream<GenerationTap> get taps;
}

/// Does nothing: the generations only run while the app is open.
class NoGenerationBackground implements GenerationBackground {
  const NoGenerationBackground();

  @override
  Future<void> showProgress(Map<int, GenerationStep> running) async {}

  @override
  Future<void> showReady(int generationId, {required String title}) async {}

  @override
  Future<void> showFailure(int generationId) async {}

  @override
  Future<bool> takePermissionQuestion() async => false;

  @override
  Future<void> requestPermission() async {}

  @override
  Stream<GenerationTap> get taps => const Stream.empty();
}

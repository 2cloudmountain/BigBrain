import 'package:flutter/foundation.dart';

import 'repositories/chat_repository.dart';
import 'repositories/generation_repository.dart';

/// Removes what the last use of the app left behind: files that nothing uses
/// any more, and answers of the chat cut by its closing.
///
/// main() calls it before the screens: no answer can be in progress yet.
///
/// Never throws: the app must open even if the phone is full. What failed is
/// tried again at the next launch. Meanwhile the files only waste space, and
/// the screens show an answer that could not be ended as interrupted.
Future<void> cleanUpAtLaunch({
  required GenerationRepository generations,
  required ChatRepository chats,
}) async {
  // One by one: a failure does not stop the next ones.
  for (final step in [
    generations.deleteUnusedFiles,
    chats.deleteUnusedFiles,
    chats.markInterruptedAnswers,
  ]) {
    try {
      await step();
    } catch (error) {
      // The type only: a message could quote the conversation.
      debugPrint('cleanUpAtLaunch: ${error.runtimeType}');
    }
  }
}

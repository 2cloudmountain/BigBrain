import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/chat_repository.dart';
import '../../domain/models/conversation.dart';

/// ViewModel of the Tchat tab: the conversations, the most recent first.
class ConversationsViewModel extends ChangeNotifier {
  ConversationsViewModel(this._chats) {
    _subscription = _chats.watchConversations().listen(
      (conversations) {
        _conversations = conversations;
        _hasError = false;
        notifyListeners();
      },
      onError: (Object error) {
        debugPrint('ConversationsViewModel: $error');
        _hasError = true;
        notifyListeners();
      },
    );
  }

  final ChatRepository _chats;
  late final StreamSubscription<List<Conversation>> _subscription;

  List<Conversation>? _conversations;
  bool _hasError = false;

  List<Conversation> get conversations => _conversations ?? const [];
  bool get isLoading => !_hasError && _conversations == null;
  bool get hasError => _hasError;

  /// Returns null if it worked, otherwise the message to show.
  Future<String?> rename(Conversation conversation, String title) async {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return 'Écrivez un titre.';
    try {
      await _chats.renameConversation(conversation.id, trimmed);
      return null;
    } catch (error) {
      debugPrint('ConversationsViewModel: ${error.runtimeType}');
      return 'Impossible de renommer la conversation.';
    }
  }

  /// Returns null if it worked, otherwise the message to show.
  Future<String?> delete(Conversation conversation) async {
    try {
      await _chats.deleteConversation(conversation.id);
      return null;
    } catch (error) {
      debugPrint('ConversationsViewModel: $error');
      return 'Impossible de supprimer la conversation.';
    }
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}

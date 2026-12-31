import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/subject_tree.dart';
import '../../domain/use_cases/chat_engine.dart';
import 'chat_texts.dart';
import 'conversation_entries.dart';

/// ViewModel of one conversation.
///
/// An answer arrives a few times per second. [entries] then changes alone; the
/// listeners of the ViewModel itself are only called for the rest: title, cost,
/// start and end of an answer, errors.
///
/// Only the type of an error is printed: its message could quote the
/// conversation.
class ConversationViewModel extends ChangeNotifier {
  /// Without [conversationId], the first question creates the conversation.
  ConversationViewModel({
    String? conversationId,
    required this._chats,
    required this._engine,
    required CourseRepository courses,
    required SubjectRepository subjects,
    required this._showsCosts,
  }) {
    _coursesSubscription = courses.watchAllCourses().listen((list) {
      _courses = {for (final course in list) course.id: course};
      _onLibrary();
    }, onError: _onLibraryError);
    _subjectsSubscription = subjects.watchTree().listen((tree) {
      _tree = tree;
      _onLibrary();
    }, onError: _onLibraryError);
    if (conversationId != null) _follow(conversationId);
  }

  final ChatRepository _chats;
  final ChatEngine _engine;
  final bool _showsCosts;

  late final StreamSubscription<List<CourseSummary>> _coursesSubscription;
  late final StreamSubscription<SubjectTree> _subjectsSubscription;
  final _subscriptions = <StreamSubscription<Object?>>[];

  late final _builder = ConversationEntriesBuilder(
    costText: _showsCosts ? chatCostText : null,
  );
  final _entries = ValueNotifier(ConversationEntries.empty);

  String? _id;
  Conversation? _conversation;
  List<ChatMessage>? _messages;

  /// null until the library is read.
  Map<int, CourseSummary>? _courses;
  SubjectTree? _tree;
  var _libraryVersion = 0;

  ChatStatus? _status;
  String? _cost;
  String? _actionError;
  bool _isGone = false;
  bool _hasError = false;
  bool _isSending = false;
  bool _isDisposed = false;

  ValueListenable<ConversationEntries> get entries => _entries;

  String get title => _conversation?.title ?? untitledConversation;

  /// Of the whole conversation. null: nothing to show.
  String? get cost => _cost;

  bool get isAnswering => _status != null;

  /// True while a question is being saved.
  bool get isSending => _isSending;

  /// Why the last action of the user did not work.
  String? get actionError => _actionError;

  bool get isLoading =>
      _id != null &&
      !_isGone &&
      !_hasError &&
      !_isNew &&
      (_messages == null || _conversation == null);

  /// The first question was just asked: nothing to load.
  bool _isNew = false;

  /// The conversation does not exist (any more).
  bool get isGone => _isGone;
  bool get hasError => _hasError;

  void _follow(String id) {
    _id = id;
    // Before the messages: an answer in progress is known as such at once.
    _status = _engine.statusOf(id);
    _subscriptions.addAll([
      _engine.watchStatus(id).listen(_onStatus),
      _chats.watchConversation(id).listen((conversation) {
        if (conversation == null) {
          _isGone = true;
        } else {
          _conversation = conversation;
          _updateCost();
        }
        notifyListeners();
      }, onError: _onError),
      _chats.watchMessages(id).listen(_onMessages, onError: _onError),
    ]);
  }

  void _onError(Object error) {
    debugPrint('ConversationViewModel: ${error.runtimeType}');
    // What is already shown stays.
    if (_messages != null) return;
    _hasError = true;
    notifyListeners();
  }

  void _onLibraryError(Object error) {
    // The documents can still be opened: see _resolve.
    debugPrint('ConversationViewModel (library): $error');
  }

  void _onLibrary() {
    _libraryVersion++;
    _updateEntries();
  }

  void _onMessages(List<ChatMessage> messages) {
    final isFirst = _messages == null;
    // Read before the end of the answer, but received after it.
    final known = _messages?.lastOrNull;
    if (_status == null &&
        known != null &&
        messages.lastOrNull?.id == known.id &&
        messages.last.state == AnswerState.inProgress &&
        known.state != AnswerState.inProgress) {
      return;
    }
    _messages = messages;
    final hasNewCost = _updateCost();
    _updateEntries();
    if (isFirst || hasNewCost) notifyListeners();
  }

  Future<void> _onStatus(ChatStatus? status) async {
    if (status != null) {
      final wasAnswering = isAnswering;
      _status = status;
      if (!wasAnswering) {
        _actionError = null;
        notifyListeners();
      }
      _updateEntries();
      return;
    }
    if (!isAnswering) return;
    // The end of the answer is saved, but maybe not received yet: without it,
    // the answer would look interrupted for a moment.
    List<ChatMessage>? messages;
    try {
      messages = await _chats.getMessages(_id!);
    } catch (error) {
      debugPrint('ConversationViewModel: ${error.runtimeType}');
    }
    if (_isDisposed || _engine.statusOf(_id!) != null) return;
    _status = null;
    if (messages != null && messages.isNotEmpty) _messages = messages;
    _updateCost();
    _updateEntries();
    notifyListeners();
  }

  void _updateEntries() {
    final messages = _messages;
    if (messages == null) return;
    _entries.value = _builder.build(
      messages,
      status: _status,
      resolve: _resolve,
      libraryVersion: _libraryVersion,
    );
  }

  DocumentLink _resolve(UsedDocument document) {
    final courses = _courses;
    final course = courses?[document.courseId];
    return (
      // Until the library is read, trust the message.
      courseId: courses == null ? document.courseId : course?.id,
      title: course?.title ?? document.title,
      kind: course?.kind,
      subject: course == null
          ? null
          : _tree?.pathTo(course.subjectId).lastOrNull?.name,
    );
  }

  /// True if the text changed.
  bool _updateCost() {
    if (!_showsCosts) return false;
    final cost = chatCostText([
      ...?_conversation?.usage,
      for (final message in _messages ?? const <ChatMessage>[])
        ...message.usage,
    ]);
    if (cost == _cost) return false;
    _cost = cost;
    return true;
  }

  /// Asks a question. Returns true if it was saved: the answer then arrives by
  /// itself. Otherwise nothing was sent, and [actionError] says why.
  Future<bool> ask(String text) async {
    if (_isSending || isAnswering || text.trim().isEmpty) return false;
    _isSending = true;
    _actionError = null;
    notifyListeners();
    String? error;
    try {
      final ids = await _engine.ask(text.trim(), conversationId: _id);
      if (_id == null && !_isDisposed) {
        _isNew = true;
        _follow(ids.conversationId);
      }
    } on ConversationGoneException {
      _isGone = true;
      error = '';
    } catch (e) {
      debugPrint('ConversationViewModel: ${e.runtimeType}');
      error =
          'La question n’a pas pu être enregistrée. Vérifiez l’espace libre du '
          'téléphone, puis réessayez.';
    }
    _isSending = false;
    if (_isDisposed) return error == null;
    _actionError = error;
    notifyListeners();
    return error == null;
  }

  /// Asks again for the last answer: a paid call.
  Future<void> retry(String answerId) async {
    if (_isSending || isAnswering) return;
    _actionError = null;
    try {
      await _engine.retry(_id!, answerId);
    } catch (e) {
      debugPrint('ConversationViewModel: ${e.runtimeType}');
      _actionError =
          'Impossible de réessayer. Vérifiez l’espace libre du téléphone.';
      if (!_isDisposed) notifyListeners();
    }
  }

  void stop() => _engine.stop(_id!);

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _coursesSubscription.cancel();
    _subjectsSubscription.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _entries.dispose();
    super.dispose();
  }
}

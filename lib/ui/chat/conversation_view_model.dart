import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/card_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/conversation.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/subject_tree.dart';
import '../../domain/use_cases/chat_engine.dart';
import '../core/photo_adding.dart';
import '../core/photo_turns.dart';
import 'chat_photo.dart';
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
  /// Without [conversationId], the first question creates the conversation, with
  /// the card [cardId] and its course if there is one.
  ConversationViewModel({
    String? conversationId,
    this._cardId,
    required this._chats,
    required this._engine,
    required this._courseRepository,
    required this._cards,
    required this._pages,
    required this._ai,
    required SubjectRepository subjects,
    required this._showsCosts,
  }) {
    _coursesSubscription = _courseRepository.watchAllCourses().listen((list) {
      _courses = {for (final course in list) course.id: course};
      _onLibrary();
    }, onError: _onLibraryError);
    _subjectsSubscription = subjects.watchTree().listen((tree) {
      _tree = tree;
      _onLibrary();
    }, onError: _onLibraryError);
    if (conversationId != null) {
      _follow(conversationId);
    } else if (_cardId != null) {
      _loadCard(_cardId);
    }
    // The Tchat tab stays alive while the user is in the settings.
    _providerSubscription = _ai.providerChanges.listen((_) => _loadNotice());
    _loadNotice();
  }

  final int? _cardId;
  final ChatRepository _chats;
  final ChatEngine _engine;
  final CourseRepository _courseRepository;
  final CardRepository _cards;
  final PageRepository _pages;
  final AiRepository _ai;
  final bool _showsCosts;

  late final StreamSubscription<List<CourseSummary>> _coursesSubscription;
  late final StreamSubscription<SubjectTree> _subjectsSubscription;
  late final StreamSubscription<void> _providerSubscription;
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

  /// The card that will leave with the first question.
  AttachedCard? _card;
  bool _isCardGone = false;

  List<AiFile> _photos = const [];
  int _toPrepare = 0;
  bool _isPicking = false;
  bool _areAnswersInvented = false;

  /// The question being corrected.
  String? _editedId;

  /// The photos that were ready to leave before the correction.
  List<AiFile> _draftPhotos = const [];
  late final _turns = PhotoTurns(
    turnPhoto: _pages.turnPhoto,
    // A correction can start while a photo of the draft is being turned.
    photos: () => [..._photos, ..._draftPhotos],
    onTurned: (turned) {
      _photos = replacePhoto(_photos, turned);
      _draftPhotos = replacePhoto(_draftPhotos, turned);
    },
    onChanged: notifyListeners,
  );
  final _canEdit = ValueNotifier(false);

  /// In one question. An exercise with its figures rarely needs more, and more
  /// would fill the context of the AI: about 4,800 tokens each. Reaching the
  /// summary threshold takes ten: the requests stay well under what the API
  /// accepts (20 big images, 32 MB).
  static const maxPhotos = 5;

  static const _tooManyPhotos =
      'Une question a $maxPhotos photos au maximum : les suivantes n’ont pas '
      'été ajoutées.';

  ValueListenable<ConversationEntries> get entries => _entries;

  /// True if a question can be corrected: not during an answer.
  ValueListenable<bool> get canEdit => _canEdit;

  bool get isEditing => _editedId != null;

  /// True if more than one answer will be lost.
  bool get isEditingOlderQuestion {
    final messages = _messages ?? const [];
    final index = messages.indexWhere((message) => message.id == _editedId);
    return index >= 0 && index < messages.length - 2;
  }

  /// null until the first question of a new conversation is saved.
  String? get conversationId => _id;

  String get title => _conversation?.title ?? untitledConversation;

  /// Of the whole conversation. null: nothing to show.
  String? get cost => _cost;

  bool get isAnswering => _status != null;

  /// True while a question is being saved.
  bool get isSending => _isSending;

  /// Why the last action of the user did not work.
  String? get actionError => _actionError;

  bool get isLoading => _id == null
      ? _cardId != null && _card == null && !_isCardGone && !_hasError
      : !_isGone &&
            !_hasError &&
            !_isNew &&
            (_messages == null || _conversation == null);

  /// The first question was just asked: nothing to load.
  bool _isNew = false;

  /// The conversation does not exist (any more).
  bool get isGone => _isGone;

  /// The card to join does not exist (any more).
  bool get isCardGone => _isCardGone;

  /// What will leave with the first question, until it is sent.
  AttachedCard? get cardToSend => _id == null ? _card : null;

  /// The course of [cardToSend].
  DocumentLink? get courseToSend => switch (cardToSend) {
    null => null,
    final card => _resolve(
      UsedDocument(courseId: card.courseId, title: card.courseTitle),
    ),
  };

  /// The photos that will leave with the question.
  List<AiFile> get photos => _photos;

  /// How many photos are still being shrunk.
  int get toPrepare => _toPrepare;

  bool get canAddPhotos =>
      !_isPicking && !_isSending && _photos.length < maxPhotos;

  /// False while a photo would be left behind, or leave before it is turned.
  bool get canSend => !_isPicking && !_isSending && !_turns.isTurning;

  /// True if the screen must say that the answers are invented.
  bool get areAnswersInvented => _areAnswersInvented;

  ReadPhoto get readPhoto => _chats.readPhoto;
  bool get hasError => _hasError;

  Future<void> _loadCard(int id) async {
    try {
      final card = await _cards.getCard(id);
      final course = await _courseRepository.findCourse(card.courseId);
      if (course == null) throw StateError('no course');
      // A copy: the conversation keeps it whatever happens to the card.
      _card = AttachedCard(
        cardId: card.id,
        context: card.context,
        front: card.front,
        back: card.back,
        courseId: course.id,
        courseTitle: course.title,
      );
    } on StateError {
      _isCardGone = true;
    } catch (error) {
      debugPrint('ConversationViewModel: ${error.runtimeType}');
      _hasError = true;
    }
    notifyListeners();
  }

  Future<void> _loadNotice() async {
    final before = _areAnswersInvented;
    try {
      _areAnswersInvented = await _ai.mustTellAnswersAreInvented();
    } catch (error) {
      debugPrint('ConversationViewModel: ${error.runtimeType}');
    }
    if (_areAnswersInvented != before) notifyListeners();
  }

  /// See PagePicker: the photos taken for a conversation never go to another
  /// one.
  String get _photoAsker => switch ((_id, _cardId)) {
    (final id?, _) => 'conversation:$id',
    (null, final cardId?) => 'conversation:card:$cardId',
    _ => 'conversation:new',
  };

  /// To call once, when the screen opens.
  Future<void> recoverPhotos() =>
      _addPhotos(() => _pages.recoverPhotos(_photoAsker));

  Future<void> takePhoto() => _addPhotos(() => _pages.takePhoto(_photoAsker));

  Future<void> choosePhotos() =>
      _addPhotos(() => _pages.choosePhotos(_photoAsker));

  Future<void> _addPhotos(Future<List<XFile>> Function() pick) async {
    if (!canAddPhotos) return;
    _isPicking = true;
    _actionError = null;
    notifyListeners();
    final edited = _editedId;
    final error = await addPhotos(
      pick: pick,
      prepare: _pages.preparePhoto,
      onToPrepare: (count) {
        _toPrepare = count;
        notifyListeners();
      },
      onReady: (photo) => _photos = [..._photos, photo],
      // They were for the correction: given up, it does not leave them in the
      // draft.
      isClosed: () => _isDisposed || _editedId != edited,
      room: maxPhotos - _photos.length,
      tooManyMessage: _tooManyPhotos,
    );
    _isPicking = false;
    _toPrepare = 0;
    _actionError = error;
    notifyListeners();
  }

  /// Starts to correct a question: its photos are ready to leave again. Returns
  /// its text, or null if it cannot be corrected.
  String? startEditing(String questionId) {
    final question = _messages
        ?.where((message) => message.id == questionId)
        .firstOrNull;
    if (question == null || !_canEdit.value) return null;
    if (!isEditing) _draftPhotos = _photos;
    _editedId = questionId;
    _photos = const [];
    _actionError = null;
    if (question.photos.isEmpty) {
      notifyListeners();
    } else {
      _loadEditedPhotos(question.photos);
    }
    return question.text;
  }

  Future<void> _loadEditedPhotos(List<String> paths) async {
    // Until they are all here, the question cannot leave without them.
    _isPicking = true;
    _toPrepare = paths.length;
    notifyListeners();
    final edited = _editedId;
    final photos = <AiFile>[];
    for (final path in paths) {
      try {
        photos.add(await _chats.readPhoto(path));
      } catch (error) {
        // No longer on the phone.
        debugPrint('ConversationViewModel: ${error.runtimeType}');
      }
    }
    _isPicking = false;
    _toPrepare = 0;
    if (_editedId == edited) _photos = photos;
    notifyListeners();
  }

  void cancelEditing() {
    if (_isSending) return;
    _endEditing();
    _actionError = null;
    notifyListeners();
  }

  void _endEditing() {
    _editedId = null;
    _photos = _draftPhotos;
    _draftPhotos = const [];
  }

  /// How to draw the original of a photo. See PhotoTurns.shownTurns.
  int shownTurns(AiFile photo) => _turns.shownTurns(photo);

  /// Turns a photo a quarter turn clockwise.
  Future<void> turnPhoto(AiFile photo) async {
    if (_isSending) return;
    _actionError = null;
    final error = await _turns.turn(photo);
    if (error == null) return;
    _actionError = error;
    notifyListeners();
  }

  void removePhoto(AiFile photo) {
    if (_isSending) return;
    _turns.forget(photo);
    _photos = _photos
        .where((other) => other.original != photo.original)
        .toList();
    _actionError = null;
    notifyListeners();
  }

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
          _updateEntries();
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
    // Its course may have been read, renamed or deleted.
    if (cardToSend != null) notifyListeners();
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
      attachedCourse: (_conversation?.card ?? _card)?.courseTitle,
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
    if (!canSend || isAnswering) return false;
    if (text.trim().isEmpty && _photos.isEmpty) return false;
    _isSending = true;
    _actionError = null;
    notifyListeners();
    String? error;
    try {
      final ids = await _engine.ask(
        text.trim(),
        conversationId: _id,
        card: cardToSend,
        photos: _photos,
        replacing: _editedId,
      );
      _endEditing();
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
    if (_isDisposed) return;
    // Not while photos arrive: they are for the question being written.
    _canEdit.value = _id != null && !isAnswering && !_isSending && !_isPicking;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _turns.close();
    _coursesSubscription.cancel();
    _subjectsSubscription.cancel();
    _providerSubscription.cancel();
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _entries.dispose();
    _canEdit.dispose();
    super.dispose();
  }
}

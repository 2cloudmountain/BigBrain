import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../../data/repositories/chat_repository.dart';
import '../../data/services/ai/chat_service.dart';
import '../generation/ai_prompts.dart';
import '../generation/chat_summary.dart' as summaries;
import '../generation/chat_title.dart';
import '../generation/chat_turns.dart';
import '../models/ai_exception.dart';
import '../models/ai_request.dart';
import '../models/ai_usage.dart';
import '../models/chat_exchange.dart';
import '../models/chat_history_entry.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import 'library_tools.dart';

/// What the AI is doing for an answer in progress. Only for the screen: it is
/// not saved.
sealed class ChatStatus {
  const ChatStatus();
}

/// Waiting for the AI: it thinks, or the request is on its way.
class ChatThinking extends ChatStatus {
  const ChatThinking();
}

/// The conversation has become long: the AI summarizes it for itself, before
/// the question.
class ChatSummarizing extends ChatStatus {
  const ChatSummarizing();
}

class ChatSearching extends ChatStatus {
  const ChatSearching(this.words);

  final String words;
}

class ChatReading extends ChatStatus {
  const ChatReading(this.title);

  /// Of the document.
  final String title;
}

/// The text is arriving.
class ChatWriting extends ChatStatus {
  const ChatWriting();
}

/// Thrown when a question is asked before the end of the previous answer.
class AnswerInProgressException implements Exception {
  const AnswerInProgressException();
}

/// Gets the answers of the chat: sends the questions to the AI, runs the tools
/// it asks for, and saves everything in ChatRepository as it arrives.
///
/// An answer continues when its screen is closed. The screens follow its text
/// with ChatRepository.watchMessages, and what the AI does with [watchStatus].
class ChatEngine {
  ChatEngine({
    required this._chats,
    required this._tools,
    required this._chooseService,
    required this._loadPrompt,
    this._summaryThreshold = summaries.summaryThreshold,
  });

  final ChatRepository _chats;
  final LibraryTools _tools;

  /// AiRepository.getChatService in the app.
  final Future<ChatService> Function() _chooseService;

  /// Reads a file of assets/ (rootBundle.loadString in the app).
  final Future<String> Function(String path) _loadPrompt;

  /// Only changed by the tests.
  final int _summaryThreshold;

  /// After that many rounds of tools for one question, the AI must answer.
  static const maxToolRounds = 6;

  /// In one round. More would fill the memory of the AI at once.
  static const maxCallsPerRound = 6;

  /// The answers in progress, by conversation.
  final _jobs = <String, _Job>{};

  /// The conversations whose title is being written.
  final _titling = <String>{};

  /// The conversations whose status changed.
  final _changes = StreamController<String>.broadcast(sync: true);

  /// Saves a question and starts its answer, without waiting for it. See
  /// ChatRepository.addQuestion for the parameters and the errors; a FileSystem
  /// or database error means that nothing was saved or sent.
  ///
  /// Throws an [AnswerInProgressException] if the conversation is answering.
  ///
  /// [replacing]: the question that this one corrects. It is deleted with all
  /// that follows it: the AI answers as if they had never existed.
  Future<NewQuestion> ask(
    String text, {
    String? conversationId,
    AttachedCard? card,
    List<AiFile> photos = const [],
    String? replacing,
  }) async {
    if (text.trim().isEmpty && photos.isEmpty) {
      throw ArgumentError('Nothing to ask.');
    }
    final job = _Job();
    if (conversationId != null) _reserve(conversationId, job);
    final NewQuestion ids;
    try {
      ids = await _chats.addQuestion(
        text,
        conversationId: conversationId,
        card: card,
        photos: photos,
        replacing: replacing,
      );
    } catch (_) {
      if (conversationId != null) _release(conversationId, job);
      rethrow;
    }
    if (conversationId == null) _reserve(ids.conversationId, job);
    _start(job, ids.conversationId, ids.answerId);
    return ids;
  }

  /// Asks again for the last answer of a conversation, from its start: a paid
  /// call, so only when the user wants it.
  ///
  /// Returns false, and does nothing, if this answer is complete, in progress,
  /// not the last one, or deleted.
  Future<bool> retry(String conversationId, String answerId) async {
    if (_jobs.containsKey(conversationId)) return false;
    final job = _Job();
    _reserve(conversationId, job);
    var isRestarted = false;
    try {
      // Older answers cannot change: what follows them depends on them.
      final last = (await _chats.getMessages(conversationId)).lastOrNull;
      if (last == null || last.id != answerId) return false;
      if (last.state == AnswerState.inProgress) {
        // Its end could not be saved (phone full).
        await _chats.endAnswer(answerId, AnswerState.interrupted);
      }
      isRestarted = await _chats.restartAnswer(answerId);
    } finally {
      if (!isRestarted) _release(conversationId, job);
    }
    if (isRestarted) _start(job, conversationId, answerId);
    return isRestarted;
  }

  /// Stops the answer in progress. The text already received is kept. Does
  /// nothing if there is none.
  void stop(String conversationId) => _jobs[conversationId]?.stop();

  /// null if no answer is in progress.
  ChatStatus? statusOf(String conversationId) => _jobs[conversationId]?.status;

  /// The current status, then each change.
  Stream<ChatStatus?> watchStatus(String conversationId) =>
      Stream.multi((listener) {
        listener.add(statusOf(conversationId));
        final changes = _changes.stream
            .where((id) => id == conversationId)
            .listen((_) => listener.add(statusOf(conversationId)));
        listener.onCancel = changes.cancel;
      });

  /// Completes when no answer is in progress in this conversation.
  Future<void> whenIdle(String conversationId) async =>
      _jobs[conversationId]?.finished.future;

  /// How many tokens the AI had in front of it at the end of its last call: the
  /// size of the conversation. 0 before the first answer.
  static int contextTokens(List<ChatMessage> messages) =>
      messages
          .where((message) => message.usage.isNotEmpty)
          .lastOrNull
          ?.usage
          .last
          .contextTokens ??
      0;

  void _reserve(String conversationId, _Job job) {
    if (_jobs.containsKey(conversationId)) {
      throw const AnswerInProgressException();
    }
    _jobs[conversationId] = job;
    _changes.add(conversationId);
  }

  void _release(String conversationId, _Job job) {
    _jobs.remove(conversationId);
    _changes.add(conversationId);
    job.finished.complete();
  }

  void _start(_Job job, String conversationId, String answerId) {
    job
      ..conversationId = conversationId
      ..answerId = answerId;
    unawaited(_run(job).whenComplete(() => _release(conversationId, job)));
  }

  void _setStatus(_Job job, ChatStatus status) {
    // Hundreds of pieces of text arrive: one change is enough.
    if (job.status is ChatWriting && status is ChatWriting) return;
    job.status = status;
    _changes.add(job.conversationId);
  }

  /// From the question to the saved end of the answer. Never throws.
  Future<void> _run(_Job job) async {
    // Nobody waits for the answer of a deleted conversation.
    final deletion = _chats.watchConversation(job.conversationId).listen((
      conversation,
    ) {
      if (conversation == null) job.stop();
    }, onError: (_) {});
    AnswerState state;
    AiException? error;
    ChatService? service;
    try {
      service = await _chooseService();
      await _answer(job, service);
      state = AnswerState.complete;
    } on _StoppedException {
      state = AnswerState.stopped;
    } on AiException catch (e) {
      final isCut = e.kind == AiErrorKind.network && job.hasStarted;
      state = isCut ? AnswerState.interrupted : AnswerState.failed;
      if (!isCut) error = e;
    } on Exception catch (e) {
      // The database: phone full. The type only: a message could quote the
      // conversation.
      state = AnswerState.failed;
      error = AiException(AiErrorKind.notSaved, '${e.runtimeType}');
    } catch (e) {
      state = AnswerState.failed;
      error = AiException(AiErrorKind.unexpected, '${e.runtimeType}');
    }
    await deletion.cancel();

    // The AI may have refused something in the history (a photo, its length).
    // The next question starts a new one, or it would be refused too.
    if (const {
      AiErrorKind.tooLarge,
      AiErrorKind.unexpected,
      AiErrorKind.missingFiles,
    }.contains(error?.kind)) {
      await _try(() => _chats.clearHistory(job.conversationId));
    }
    Future<void> end() => _chats.endAnswer(
      job.answerId,
      state,
      error: error,
      // Required by the documentation of Claude: what was written before a
      // refusal must not be shown as an answer.
      keepText: error?.kind != AiErrorKind.refused,
    );
    // If it fails twice, the next launch marks the answer as interrupted, and
    // retry() works before that.
    if (!await _try(end)) await _try(end);
    if (state == AnswerState.complete) {
      // Not awaited: the next question does not have to wait for it.
      unawaited(_writeTitle(job.conversationId, service!));
    }
  }

  /// Asks the AI for a title, after the first complete answer. If it fails, the
  /// next complete answer gives one more chance, and only one. Never throws.
  Future<void> _writeTitle(String conversationId, ChatService service) async {
    if (!_titling.add(conversationId)) return;
    var isOutdated = false;
    try {
      final conversation = await _chats.getConversation(conversationId);
      if (conversation == null || conversation.title != null) return;
      final messages = await _chats.getMessages(conversationId);
      final answers = messages
          .where(
            (message) =>
                message.role == ChatRole.assistant &&
                message.state == AnswerState.complete,
          )
          .toList();
      if (answers.isEmpty || answers.length > 2) return;
      final answer = answers.first;
      final question = messages[messages.indexOf(answer) - 1];
      final text = await _askAside(
        service,
        ChatRequest(
          purpose: ChatPurpose.title,
          instructions: (await _loadPrompt(titlePromptPath)).trim(),
          tools: const [],
          history: [
            service.encode(
              ChatTurn(ChatRole.user, titleRequestText(question, answer)),
            ),
          ],
          readPhoto: _chats.readPhoto,
          // It is over in a few seconds, and nobody waits for it.
          whenStopped: Completer<void>().future,
          isStopped: () => false,
        ),
        conversationId: conversationId,
      );
      final title = cleanTitle(text);
      if (title != null) {
        isOutdated = !await _chats.saveGeneratedTitle(
          conversationId,
          title,
          answerId: answer.id,
        );
      }
    } catch (_) {
      // The conversation keeps its default title.
    } finally {
      _titling.remove(conversationId);
    }
    // The question was corrected meanwhile. If its new answer already ended, it
    // found this title being written, and asked for none.
    if (isOutdated) await _writeTitle(conversationId, service);
  }

  /// Makes a call that is not an answer: its text is returned, not shown, and
  /// what it used is counted in the conversation, even if it fails.
  Future<String> _askAside(
    ChatService service,
    ChatRequest request, {
    required String conversationId,
  }) async {
    final text = StringBuffer();
    final end = await _receive(
      service,
      request,
      onText: text.write,
      saveUsage: (usage) => _chats.addConversationUsage(conversationId, usage),
    );
    if (end.reason != ChatEndReason.answered || '$text'.trim().isEmpty) {
      throw AiException(AiErrorKind.badAnswer, end.reason.name);
    }
    return '$text'.trim();
  }

  static Future<bool> _try(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _answer(_Job job, ChatService service) async {
    final instructions = await buildChatPrompt(_loadPrompt);
    job.throwIfStopped();
    var history = await _prepare(job, service, instructions);
    var isNewHistory = false;

    for (var round = 0; ; round++) {
      job.throwIfStopped();
      _setStatus(job, const ChatThinking());
      final ChatCallEnded end;
      try {
        end = await _call(
          job,
          service,
          instructions,
          history,
          canUseTools: round < maxToolRounds,
        );
      } on UnusableHistoryException catch (error) {
        // Refused before any answer, so not billed: one new attempt, with a
        // history made again from the messages.
        if (round > 0 || isNewHistory) throw error.cause;
        isNewHistory = true;
        history = await _prepare(job, service, instructions, isForcedNew: true);
        round--;
        continue;
      }
      switch (end.reason) {
        case ChatEndReason.answered:
          if (!job.hasTextInCall) {
            // Not "unexpected": nothing was refused, so the history stays, with
            // what the AI read. The next question continues it.
            throw const AiException(AiErrorKind.badAnswer, 'empty answer');
          }
          await _save(job, history: [end.answer!]);
          return;
        case ChatEndReason.refused:
          throw const AiException(AiErrorKind.refused);
        case ChatEndReason.truncated:
          throw const AiException(AiErrorKind.truncated);
        case ChatEndReason.contextFull:
          throw const AiException(AiErrorKind.tooLarge);
        case ChatEndReason.toolCalls:
          final results = await _runTools(
            job,
            end.toolCalls,
            isLast: round == maxToolRounds - 1,
          );
          job.throwIfStopped();
          // Together: a call without its result makes a history invalid.
          final entries = [end.answer!, service.encode(results.content)];
          await _save(job, documents: results.documents, history: entries);
          history = [...history, ...entries];
      }
    }
  }

  Future<({ChatToolResults content, List<UsedDocument> documents})> _runTools(
    _Job job,
    List<ChatToolCall> calls, {
    required bool isLast,
  }) async {
    final results = <ChatToolResult>[];
    final documents = <UsedDocument>[];
    for (final (index, call) in calls.indexed) {
      job.throwIfStopped();
      if (index >= maxCallsPerRound) {
        results.add(
          ChatToolResult(
            callId: call.id,
            text: 'Au plus $maxCallsPerRound appels à la fois : redemande.',
            isError: true,
          ),
        );
        continue;
      }
      final (:result, :document) = await _tools.run(
        call,
        onAction: (action) => _setStatus(job, switch (action) {
          SearchingLibrary(:final words) => ChatSearching(words),
          ReadingDocument(:final title) => ChatReading(title),
        }),
      );
      results.add(result);
      if (document != null) documents.add(document);
    }
    return (
      content: ChatToolResults(results, note: isLast ? lastRoundNote : null),
      documents: documents,
    );
  }

  /// Makes one call for an answer, and saves its text and what it used, even if
  /// it does not end well.
  Future<ChatCallEnded> _call(
    _Job job,
    ChatService service,
    String instructions,
    List<ChatHistoryEntry> history, {
    required bool canUseTools,
  }) {
    job.hasTextInCall = false;
    return _receive(
      service,
      ChatRequest(
        instructions: instructions,
        tools: LibraryTools.definitions,
        history: history,
        readPhoto: _chats.readPhoto,
        whenStopped: job.stopped.future,
        isStopped: () => job.isStopped,
        canUseTools: canUseTools,
      ),
      onStarted: () => job.hasStarted = true,
      onText: (text) => _addText(job, text),
      saveUsage: (usage) => _save(job, usage: usage),
    );
  }

  /// Sends [request] and waits for its end. Throws a _StoppedException as soon
  /// as it is stopped.
  Future<ChatCallEnded> _receive(
    ChatService service,
    ChatRequest request, {
    void Function()? onStarted,
    required void Function(String text) onText,
    required Future<void> Function(List<AiUsage> usage) saveUsage,
  }) async {
    final ended = Completer<ChatCallEnded>();
    void fail(Object error, [StackTrace? trace]) {
      if (!ended.isCompleted) ended.completeError(error, trace);
    }

    var usage = const <AiUsage>[];
    var length = 0;
    final events = service
        .send(request)
        .listen(
          (event) {
            if (ended.isCompleted) return;
            switch (event) {
              case ChatAnswerStarted():
                onStarted?.call();
              case ChatTextPiece(:final text):
                onText(text);
                length += text.length;
              case ChatUsageKnown(usage: final known):
                usage = known;
              case ChatCallEnded():
                ended.complete(event);
            }
          },
          onError: fail,
          onDone: () =>
              fail(const AiException(AiErrorKind.network, 'answer cut')),
        );
    unawaited(request.whenStopped.then((_) => fail(const _StoppedException())));

    Object? error;
    StackTrace? trace;
    ChatCallEnded? end;
    try {
      end = await ended.future;
    } catch (e, t) {
      (error, trace) = (e, t);
      // Not awaited: the service may be waiting for the network.
      events.cancel().ignore();
      if (usage.isNotEmpty) {
        // The AI only gives the final count at the end. Better a close
        // expense than almost none: about 3 characters per token in French
        // with formulas. The hidden thinking is not in it.
        final last = usage.last;
        usage = [
          ...usage.take(usage.length - 1),
          last.withEstimatedOutput(max(last.outputTokens, (length / 3).ceil())),
        ];
      }
    }
    // Already spent, so before anything that could fail.
    if (usage.isNotEmpty) await saveUsage(usage);
    if (end != null) return end;
    Error.throwWithStackTrace(error!, trace!);
  }

  void _addText(_Job job, String text) {
    if (!job.hasTextInCall) {
      // Empty lines before the text.
      if (text.trim().isEmpty) return;
      // The text of a new call: a new paragraph.
      if (job.hasText) _chats.appendText(job.answerId, '\n\n');
      job.hasTextInCall = job.hasText = true;
    }
    _setStatus(job, const ChatWriting());
    _chats.appendText(job.answerId, text);
  }

  Future<void> _save(
    _Job job, {
    List<AiUsage> usage = const [],
    List<UsedDocument> documents = const [],
    List<ChatHistoryEntry> history = const [],
  }) => _chats.saveCall(
    job.answerId,
    usage: usage,
    documents: documents,
    history: history,
  );

  /// The history to send, with the question at its end. All of it is saved.
  ///
  /// The saved history is continued if it was written by the same model and has
  /// all the messages since the last summary. Otherwise (other provider,
  /// restored backup, refused history) a new one is made from this summary and
  /// the readable messages.
  ///
  /// If the conversation has become too long, it is summarized first.
  Future<List<ChatHistoryEntry>> _prepare(
    _Job job,
    ChatService service,
    String instructions, {
    bool isForcedNew = false,
  }) async {
    var messages = await _chats.getMessages(job.conversationId);
    final end = messages.indexWhere((message) => message.id == job.answerId);
    final conversation = await _chats.getConversation(job.conversationId);
    // Deleted.
    if (end < 1 || conversation == null) throw const _StoppedException();
    final question = messages[end - 1];
    var summarized = _lastSummary(messages, end - 1);

    ChatHistoryEntry entryOf(ChatMessage message, ChatTurn turn) {
      final entry = service.encode(turn);
      return ChatHistoryEntry(
        provider: entry.provider,
        model: entry.model,
        content: entry.content,
        messageId: message.id,
      );
    }

    Future<ChatHistoryEntry> questionEntry(int index) async {
      final message = messages[index];
      final answer = messages.elementAtOrNull(index + 1);
      final wasRefused =
          message.id != question.id &&
          const {
            AiErrorKind.tooLarge,
            AiErrorKind.unexpected,
          }.contains(answer?.error?.kind);
      final card = index == 0 ? conversation.card : null;
      final courseId = card?.courseId;
      return entryOf(
        message,
        questionTurn(
          message,
          // The AI knew the end of the answers it has summarized, except for
          // the last one: it is told in the question that follows.
          previous:
              index == 0 ||
                  (index - 1 == summarized && message.id != question.id)
              ? null
              : messages[index - 1],
          // Its photos may be the reason of the failure.
          photos: wasRefused ? const [] : await _availablePhotos(message),
          attached: card == null
              ? null
              : attachedCardText(
                  card,
                  courseId == null ? null : await _tools.open(courseId),
                ),
        ),
      );
    }

    final history = await _chats.getHistory(job.conversationId);
    final known = {for (final entry in history) ?entry.messageId};
    // After a summary, a usable history starts with it. It may be missing (lost
    // or refused history), or not used yet (app closed just after it).
    final startsWithSummary =
        summarized < 0 ||
        messages.indexWhere((m) => m.id == history.firstOrNull?.messageId) >
            summarized;
    final isUsable =
        !isForcedNew &&
        startsWithSummary &&
        history.every(
          (entry) =>
              entry.provider == service.provider &&
              entry.model == service.model,
        ) &&
        messages
            .sublist(summarized + 1, end - 1)
            .every(
              (message) =>
                  known.contains(message.id) ||
                  // Told in the question that follows it.
                  (message.role == ChatRole.assistant &&
                      message.state != AnswerState.complete),
            );
    if (isUsable) {
      // Saved before the summary: this history stays usable if the summary
      // does not end.
      if (!known.contains(question.id)) {
        final entry = await questionEntry(end - 1);
        await _chats.saveCall(question.id, history: [entry]);
        history.add(entry);
      }
      if (!_isTooLong(history, messages.sublist(0, end - 1)) ||
          !await _summarize(
            job,
            service,
            instructions,
            // Without the question.
            history.sublist(0, history.length - 1),
            messages.sublist(summarized + 1, end - 1),
          )) {
        return history;
      }
      job.throwIfStopped();
      messages = await _chats.getMessages(job.conversationId);
      // Deleted.
      if (messages.length <= end) throw const _StoppedException();
      summarized = _lastSummary(messages, end - 1);
    }

    final start = [
      if (summarized >= 0)
        entryOf(question, summaries.summaryTurn(messages[summarized].summary!)),
      for (final (index, message)
          in messages.indexed.take(end).skip(summarized + 1))
        if (message.role == ChatRole.user)
          await questionEntry(index)
        else if (message.state == AnswerState.complete &&
            message.text.trim().isNotEmpty)
          entryOf(message, ChatTurn(ChatRole.assistant, message.text)),
    ];
    await _chats.clearHistory(job.conversationId, start: start);
    return start;
  }

  /// The index of the last message covered by a summary among the first [end]
  /// ones, or -1.
  static int _lastSummary(List<ChatMessage> messages, int end) =>
      messages.take(end).toList().lastIndexWhere((m) => m.summary != null);

  /// True if [history] must be summarized. [before]: the messages before the
  /// question.
  ///
  /// The answers older than this history do not count: they were given with a
  /// longer one, which has been summarized since.
  bool _isTooLong(List<ChatHistoryEntry> history, List<ChatMessage> before) {
    final start = before.indexWhere((m) => m.id == history.first.messageId);
    // The history starts with the question itself: nothing answered yet.
    if (start < 0) return false;
    return contextTokens(before.sublist(start)) > _summaryThreshold;
  }

  /// Summarizes [history] for the AI, and saves it on the last message covered
  /// among [messages], those since the previous summary. Returns false if it
  /// failed: the question can still be sent with the whole history.
  Future<bool> _summarize(
    _Job job,
    ChatService service,
    String instructions,
    List<ChatHistoryEntry> history,
    List<ChatMessage> messages,
  ) async {
    _setStatus(job, const ChatSummarizing());
    try {
      final end = summaries.summaryEnd(messages);
      final request = await summaries.summaryRequestTurn(
        _loadPrompt,
        keptExchanges: (messages.length - 1 - end) ~/ 2,
      );
      final summary = await _askAside(
        service,
        ChatRequest(
          purpose: ChatPurpose.summary,
          instructions: instructions,
          tools: LibraryTools.definitions,
          history: [...history, service.encode(request)],
          readPhoto: _chats.readPhoto,
          whenStopped: job.stopped.future,
          isStopped: () => job.isStopped,
        ),
        conversationId: job.conversationId,
      );
      await _chats.saveSummary(messages[end].id, summary);
      return true;
    } on _StoppedException {
      rethrow;
    } catch (_) {
      return false;
    } finally {
      _setStatus(job, const ChatThinking());
    }
  }

  Future<List<String>> _availablePhotos(ChatMessage message) async {
    final available = <String>[];
    for (final path in message.photos) {
      try {
        await _chats.readPhoto(path);
        available.add(path);
      } on FileSystemException {
        // The AI is told: see questionTurn.
      }
    }
    return available;
  }
}

/// One answer in progress.
class _Job {
  late final String conversationId;
  late final String answerId;

  ChatStatus status = const ChatThinking();

  final stopped = Completer<void>();
  final finished = Completer<void>();

  bool get isStopped => stopped.isCompleted;

  /// True once the AI has accepted a request.
  bool hasStarted = false;

  bool hasText = false;
  bool hasTextInCall = false;

  void stop() {
    if (!isStopped) stopped.complete();
  }

  void throwIfStopped() {
    if (isStopped) throw const _StoppedException();
  }
}

class _StoppedException implements Exception {
  const _StoppedException();
}

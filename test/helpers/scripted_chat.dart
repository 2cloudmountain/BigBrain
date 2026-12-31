import 'dart:async';
import 'dart:io';

import 'package:big_brain/data/services/ai/chat_service.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_provider.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/chat_exchange.dart';
import 'package:big_brain/domain/models/chat_history_entry.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/ui/core/design/app_text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_app.dart';

/// A chat where the test plays the AI, one event at a time.
class ScriptedChat implements ChatService {
  ScriptedChat({this.model = 'claude-sonnet-5-6'});

  @override
  final String model;

  /// What the AI answers when it is asked for a title. null: it fails.
  String? title;
  int titleCount = 0;

  /// All of them, for the titles too.
  final requests = <ChatRequest>[];

  static const _empty = ChatTurn(ChatRole.assistant, '');

  /// How many tokens [end] claims to have read.
  int contextTokens = 10000;

  /// One per call except for the titles, the last one is the current one.
  final calls = <StreamController<ChatEvent>>[];

  @override
  AiProvider get provider => AiProvider.fake;

  @override
  ChatHistoryEntry encode(ChatContent content) =>
      ChatHistoryEntry(provider: provider, model: model, content: '{}');

  @override
  Stream<ChatEvent> send(ChatRequest request) {
    requests.add(request);
    if (request.purpose == ChatPurpose.title) {
      titleCount++;
      return switch (title) {
        null => Stream.error(const AiException(AiErrorKind.network)),
        final title => Stream.fromIterable([
          ChatUsageKnown([AiUsage(model: model, inputTokens: 1000)]),
          ChatTextPiece(title),
          ChatCallEnded(ChatEndReason.answered, answer: encode(_empty)),
        ]),
      };
    }
    calls.add(StreamController<ChatEvent>());
    return calls.last.stream;
  }

  void start() => calls.last
    ..add(const ChatAnswerStarted())
    ..add(ChatUsageKnown([AiUsage(model: model, inputTokens: 10000)]));

  void write(String text) => calls.last.add(ChatTextPiece(text));

  void search(String words) => _callTool('search_library', {'query': words});

  void read(int courseId) =>
      _callTool('read_document', {'document_id': courseId});

  void _callTool(String name, Map<String, Object?> input) => calls.last
    ..add(
      ChatCallEnded(
        ChatEndReason.toolCalls,
        toolCalls: [
          ChatToolCall(id: 'c${calls.length}', name: name, input: input),
        ],
        answer: encode(const ChatTurn(ChatRole.assistant, '')),
      ),
    )
    ..close();

  void end([ChatEndReason reason = ChatEndReason.answered]) => calls.last
    ..add(
      ChatUsageKnown([
        AiUsage(model: model, inputTokens: contextTokens, outputTokens: 2100),
      ]),
    )
    ..add(
      ChatCallEnded(
        reason,
        answer: encode(const ChatTurn(ChatRole.assistant, '')),
      ),
    )
    ..close();

  void fail(Object error) => calls.last
    ..addError(error)
    ..close();
}

/// Lets a piece of text be saved and shown. Not pumpAndSettle: the ring of an
/// answer in progress never stops.
Future<void> pumpChat(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    // The end of a Stream.first is not in the simulated time.
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Saves [count] questions with their complete answers.
Future<String> addConversation(
  TestApp app, {
  int count = 1,
  String Function(int number)? question,
  String Function(int number)? answer,
  List<UsedDocument> documents = const [],
  List<AiUsage> usage = const [],
}) async {
  String? id;
  for (var i = 1; i <= count; i++) {
    final ids = await app.chats.addQuestion(
      question?.call(i) ?? 'Question $i',
      conversationId: id,
    );
    id = ids.conversationId;
    app.chats.appendText(ids.answerId, answer?.call(i) ?? 'Réponse $i');
    await app.chats.saveCall(ids.answerId, documents: documents, usage: usage);
    await app.chats.endAnswer(ids.answerId, AnswerState.complete);
  }
  return id!;
}

/// The real font: the one of the tests is much wider.
Future<void> loadAppFont(WidgetTester tester) => tester.runAsync(() async {
  final font = FontLoader(AppText.fontFamily);
  for (final weight in [400, 500, 600]) {
    final bytes = File('assets/fonts/Outfit-$weight.ttf').readAsBytesSync();
    font.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await font.load();
});

/// Same as [pumpChat], for an answer that ends.
Future<void> settleChat(WidgetTester tester) async {
  await pumpChat(tester);
  await tester.pumpAndSettle();
}

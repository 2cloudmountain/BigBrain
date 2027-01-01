import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/card_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/conversation.dart';
import '../../domain/use_cases/chat_engine.dart';
import '../../routing/router.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/poster_message.dart';
import '../core/design/reading_row.dart';
import '../core/design/status_line.dart';
import '../core/design/tab_scroll_scaffold.dart';
import '../core/snack_bars.dart';
import '../subjects/subject_name_dialog.dart';
import 'chat_intro.dart';
import 'chat_texts.dart';
import 'conversation_view_model.dart';
import 'conversations_view_model.dart';
import 'question_composer.dart';
import 'trial_notice.dart';

/// Tchat tab: the conversations with the AI, the most recent first.
///
/// Follows template A ("Onglet") in DESIGN.md: giant word ("T|chat"), reading
/// rows, and the message bar above the navigation, always there: sending a
/// question creates a conversation and opens it.
class ConversationsScreen extends StatefulWidget {
  const ConversationsScreen({super.key, this.clock = DateTime.now});

  /// For "Aujourd’hui" and "Hier" (overridden in tests).
  final DateTime Function() clock;

  @override
  State<ConversationsScreen> createState() => _ConversationsScreenState();
}

class _ConversationsScreenState extends State<ConversationsScreen> {
  static const List<int> _errorFriezeIndices = [0, 1];

  late final ConversationsViewModel _viewModel;
  late final AppLifecycleListener _lifecycleListener;

  /// The conversation that the next question will create.
  late ConversationViewModel _next;
  final _controller = TextEditingController();
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _viewModel = ConversationsViewModel(context.read<ChatRepository>());
    _next = _createNext()..recoverPhotos();
    // "Aujourd’hui" is wrong the next morning.
    _lifecycleListener = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _controller.dispose();
    _focusNode.dispose();
    _next.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  ConversationViewModel _createNext() => ConversationViewModel(
    chats: context.read<ChatRepository>(),
    engine: context.read<ChatEngine>(),
    courseRepository: context.read<CourseRepository>(),
    cards: context.read<CardRepository>(),
    pages: context.read<PageRepository>(),
    ai: context.read<AiRepository>(),
    subjects: context.read<SubjectRepository>(),
    showsCosts: false,
  );

  void _open(String conversationId) {
    // Otherwise the keyboard would come back with this tab.
    _focusNode.unfocus();
    // push: a conversation is above the tabs, and closing it returns here.
    context.push(Routes.conversation(conversationId));
  }

  Future<void> _send() async {
    final sent = _next;
    final text = _controller.text;
    final isSent = await sent.ask(text);
    if (!mounted || !isSent) return;
    if (_controller.text == text) _controller.clear();
    setState(() => _next = _createNext());
    _open(sent.conversationId!);
    sent.dispose();
  }

  Future<void> _rename(Conversation conversation) => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Renommer la conversation',
      fieldLabel: 'Titre de la conversation',
      confirmLabel: 'Renommer',
      initialName: conversation.title ?? '',
      onConfirm: (title) => _viewModel.rename(conversation, title),
    ),
  );

  Future<void> _delete(Conversation conversation) async {
    final messenger = ScaffoldMessenger.of(context);
    final title = conversation.title ?? untitledConversation;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text('Supprimer «\u00A0$title\u00A0»\u00A0?'),
        content: const Text(
          'Ses messages et ses photos seront supprimés. Cette action est '
          'définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final error = await _viewModel.delete(conversation);
    if (error != null) showMessage(messenger, error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.of(context).page,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
          return ListenableBuilder(
            listenable: Listenable.merge([_viewModel, _next]),
            builder: (context, _) {
              final body = _buildBody(context, isWide: isWide);
              if (_viewModel.isLoading || _viewModel.hasError) return body;
              return Column(
                children: [
                  Expanded(child: body),
                  _buildComposer(constraints),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildComposer(BoxConstraints constraints) {
    final error = _next.actionError;
    final children = [
      // Over a keyboard, the field comes first: the error scrolls in what is
      // left.
      if (error != null)
        Flexible(
          child: SingleChildScrollView(
            child: Semantics(
              liveRegion: true,
              child: StatusLine(kind: StatusKind.error, label: error),
            ),
          ),
        ),
      // In a low window, only the conversation says it.
      if (_next.areAnswersInvented &&
          constraints.maxHeight >= AppSizes.lowWindowHeight)
        const TrialNotice(),
      QuestionComposer(
        viewModel: _next,
        controller: _controller,
        focusNode: _focusNode,
        maxHeight: constraints.maxHeight * AppSizes.messageBarMaxFraction,
        onSend: _send,
      ),
    ];
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: constraints.maxHeight),
      child: Column(mainAxisSize: MainAxisSize.min, children: children),
    );
  }

  Widget _buildBody(BuildContext context, {required bool isWide}) {
    if (_viewModel.isLoading) return const Center(child: StatusRing());
    if (_viewModel.hasError) {
      return PosterMessage(
        message: 'Impossible de lire les conversations.',
        artIndices: _errorFriezeIndices,
        includeTopInset: !isWide,
      );
    }

    final conversations = _viewModel.conversations;
    return TabScrollScaffold(
      title: 'Tchat',
      leftPart: 'T',
      rightPart: 'chat',
      isWide: isWide,
      slivers: conversations.isEmpty
          ? [const SliverToBoxAdapter(child: ChatIntro())]
          : [
              if (!isWide)
                SliverToBoxAdapter(
                  child: ColoredBox(
                    color: AppColors.of(context).line,
                    child: const SizedBox(height: AppSizes.hairline),
                  ),
                ),
              SliverList.builder(
                itemCount: conversations.length,
                itemBuilder: (context, index) => _constrainWide(
                  isWide: isWide,
                  child: _buildRow(conversations[index]),
                ),
              ),
              if (isWide)
                const SliverToBoxAdapter(
                  child: SizedBox(height: AppSizes.spaceXl),
                ),
            ],
    );
  }

  Widget _buildRow(Conversation conversation) {
    return ReadingRow(
      key: ValueKey(conversation.id),
      title: conversation.title ?? untitledConversation,
      subtitle: conversationDateText(
        conversation.lastMessageAt,
        widget.clock(),
      ),
      backgroundColor: AppColors.of(context).page,
      showBottomHairline: true,
      onTap: () => _open(conversation.id),
      trailing: PopupMenuButton<void>(
        tooltip: 'Options',
        icon: const Icon(Icons.more_vert),
        itemBuilder: (context) => [
          PopupMenuItem(
            onTap: () => _rename(conversation),
            child: const Text('Renommer'),
          ),
          PopupMenuItem(
            onTap: () => _delete(conversation),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
  }

  /// On wide windows (>= 1000 dp), keeps the list capped at 680 dp aligned on
  /// the reading margin (DESIGN.md section 6, "Grand écran").
  Widget _constrainWide({required bool isWide, required Widget child}) {
    if (!isWide) return child;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: AppSizes.pageMargin),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: child,
        ),
      ),
    );
  }
}

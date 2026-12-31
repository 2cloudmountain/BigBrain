import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/chat_repository.dart';
import '../../domain/models/conversation.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/poster_message.dart';
import '../core/design/reading_row.dart';
import '../core/design/status_line.dart';
import '../core/design/tab_scroll_scaffold.dart';
import '../core/snack_bars.dart';
import 'chat_texts.dart';
import 'conversations_view_model.dart';

/// Tchat tab: the conversations with the AI, the most recent first.
///
/// Follows template A ("Onglet") in DESIGN.md: giant word ("T|chat"), reading
/// rows, and "Nouvelle conversation" above the navigation. On wide screens, this
/// action is under the giant word, as in the Fiches tab.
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

  @override
  void initState() {
    super.initState();
    _viewModel = ConversationsViewModel(context.read<ChatRepository>());
    // "Aujourd’hui" is wrong the next morning.
    _lifecycleListener = AppLifecycleListener(onResume: () => setState(() {}));
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  // push: a conversation is above the tabs, and closing it returns here.
  void _openNew() => context.push(Routes.newConversation);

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
            listenable: _viewModel,
            builder: (context, _) => _buildBody(context, isWide: isWide),
          );
        },
      ),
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
      headerExtra: isWide
          ? _constrainWide(
              isWide: true,
              child: PrimaryActionBlock(
                label: untitledConversation,
                trailing: const Icon(Icons.add),
                onPressed: _openNew,
              ),
            )
          : null,
      bottomActionLabel: isWide ? null : untitledConversation,
      bottomActionIcon: isWide ? null : Icons.add,
      onBottomAction: _openNew,
      collapsedActions: [
        CompactActionSquare(
          icon: Icons.add,
          tooltip: untitledConversation,
          onPressed: _openNew,
        ),
      ],
      slivers: conversations.isEmpty
          ? [
              SliverToBoxAdapter(
                child: _constrainWide(isWide: isWide, child: _buildEmpty()),
              ),
            ]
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

  Widget _buildEmpty() => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSizes.pageMargin,
      vertical: AppSizes.spaceXl,
    ),
    child: Text(
      'Aucune conversation. Touchez «\u00A0$untitledConversation\u00A0» pour '
      'poser une question sur vos cours.',
      style: AppText.heading.copyWith(color: AppColors.of(context).ink),
    ),
  );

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
      onTap: () => context.push(Routes.conversation(conversation.id)),
      trailing: PopupMenuButton<void>(
        tooltip: 'Options',
        icon: const Icon(Icons.more_vert),
        itemBuilder: (context) => [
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

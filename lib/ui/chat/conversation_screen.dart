import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/card_repository.dart';
import '../../data/repositories/chat_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/use_cases/chat_engine.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/choice_row.dart';
import '../core/design/collapsed_bar.dart';
import '../core/design/colored_header.dart';
import '../core/design/header_note.dart';
import '../core/design/message_bar.dart';
import '../core/design/message_top_bar.dart';
import '../core/design/pending_photos.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/design/steady_sliver.dart';
import '../core/tap_guard.dart';
import 'chat_entry_view.dart';
import 'chat_texts.dart';
import 'conversation_entries.dart';
import 'conversation_view_model.dart';
import 'joined_card.dart';

/// One conversation with the AI, or a new one.
///
/// Follows template E ("Lecture") in DESIGN.md: the colored header scrolls away
/// and gives way to a bar; on wide screens, it is a column on the left. At the
/// bottom, the message bar, or "Arrêter" while the AI answers.
///
/// The list opens at its end and follows the text that arrives, until the user
/// scrolls up. Its end grows downwards from a fixed point and the older entries
/// upwards from it (CustomScrollView.center): a long conversation opens at its
/// end without drawing what comes before.
class ConversationScreen extends StatefulWidget {
  const ConversationScreen({
    super.key,
    this.conversationId,
    this.cardId,
    this.showsCosts = showChatCosts,
  });

  /// null for a new conversation.
  final String? conversationId;

  /// For a new conversation: the card to join to the first question, with its
  /// course.
  final int? cardId;

  /// Only changed by the tests.
  final bool showsCosts;

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  /// No folder: the same art for all the conversations (DESIGN.md section 5).
  static const _artIndex = 2;
  static const List<int> _errorFriezeIndices = [0, 1];
  static const double _collapseHysteresis = 12;

  /// Closer to the end than that, the list follows the text again.
  static const double _endTolerance = 8;

  static const double _cacheExtent = 600;

  late final ConversationViewModel _viewModel;
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  final _scrollController = ScrollController();
  final _headerKey = GlobalKey();
  static const _recentKey = ValueKey('recent');

  /// True once the colored header is off screen.
  final _isCollapsed = ValueNotifier(false);

  /// False while the list goes to its end for the first time.
  late final _isPlaced = ValueNotifier(widget.conversationId == null);

  /// True while the list must stay at its end.
  late bool _followsEnd = widget.conversationId != null;
  bool _isGoingToEnd = false;
  bool _isJumping = false;
  double _lastPixels = 0;

  /// True while "Photo" and "Galerie" are shown.
  bool _isChoosingPhotos = false;

  /// What was drawn for each entry. Flutter does not rebuild a widget given
  /// again: only what changed in the conversation is drawn.
  final _views = Expando<Widget>();

  @override
  void initState() {
    super.initState();
    _viewModel = ConversationViewModel(
      conversationId: widget.conversationId,
      cardId: widget.cardId,
      chats: context.read<ChatRepository>(),
      engine: context.read<ChatEngine>(),
      courseRepository: context.read<CourseRepository>(),
      cards: context.read<CardRepository>(),
      pages: context.read<PageRepository>(),
      ai: context.read<AiRepository>(),
      subjects: context.read<SubjectRepository>(),
      showsCosts: widget.showsCosts,
    );
    _viewModel.recoverPhotos();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _controller.dispose();
    _focusNode.dispose();
    _isCollapsed.dispose();
    _isPlaced.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _onScroll() {
    final position = _scrollController.position;
    final pixels = position.pixels;
    final distance = position.maxScrollExtent - pixels;
    if (_isJumping) {
      // Already known: the list goes to its end.
    } else if (pixels < _lastPixels) {
      // Up: the user, or the screen reader for them.
      _followsEnd = distance < 1;
    } else if (distance <= _endTolerance) {
      _followsEnd = true;
    }
    _lastPixels = pixels;
    _updateBar();
  }

  void _updateBar() {
    final header = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (header == null || !header.hasSize || !_scrollController.hasClients) {
      return;
    }
    final threshold = header.size.height;
    final position = _scrollController.position;
    final hidden = position.pixels - position.minScrollExtent;
    _isCollapsed.value =
        position.maxScrollExtent - position.minScrollExtent >= threshold &&
        hidden >= threshold - (_isCollapsed.value ? _collapseHysteresis : 0);
  }

  bool _onMetrics(ScrollMetricsNotification notification) {
    // depth 0: this list, not a wide formula inside it.
    if (notification.depth != 0) return false;
    // A list that becomes shorter moves without scrolling.
    _lastPixels = notification.metrics.pixels;
    _updateBar();
    if (_followsEnd) _goToEnd();
    return false;
  }

  /// Several frames may be needed: the height of what was never drawn is only
  /// estimated.
  void _goToEnd({int attempts = 20}) {
    if (_isGoingToEnd) return;
    _isGoingToEnd = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        _isGoingToEnd = false;
        if (!mounted || !_followsEnd || !_scrollController.hasClients) return;
        final position = _scrollController.position;
        // Never against the finger of the user. The list also moves by itself,
        // when it becomes shorter: that move must not win over the end.
        if (position.isScrollingNotifier.value &&
            position.userScrollDirection != ScrollDirection.idle) {
          return;
        }
        final distance = position.maxScrollExtent - position.pixels;
        if (distance.abs() > 0.5 && attempts > 0) {
          _isJumping = true;
          position.jumpTo(position.maxScrollExtent);
          _isJumping = false;
          _goToEnd(attempts: attempts - 1);
        } else {
          _isPlaced.value = true;
        }
      })
      ..ensureVisualUpdate();
  }

  Future<void> _send() async {
    final text = _controller.text;
    _followsEnd = true;
    if (_isChoosingPhotos) setState(() => _isChoosingPhotos = false);
    final isSent = await _viewModel.ask(text);
    if (!mounted) return;
    if (isSent && _controller.text == text) _controller.clear();
    _goToEnd();
  }

  void _togglePhotoChoice() {
    // The keyboard would leave no room for the choices.
    if (!_isChoosingPhotos) _focusNode.unfocus();
    setState(() => _isChoosingPhotos = !_isChoosingPhotos);
  }

  Future<void> _addPhotos(Future<void> Function() add) async {
    setState(() => _isChoosingPhotos = false);
    await add();
    // A message about these photos is at the end of the list.
    if (!mounted || _viewModel.actionError == null) return;
    _followsEnd = true;
    _goToEnd();
  }

  void _retry(String answerId) {
    _followsEnd = true;
    _viewModel.retry(answerId);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.of(context).paper,
      body: LayoutBuilder(
        builder: (context, constraints) => ListenableBuilder(
          listenable: _viewModel,
          builder: (context, _) {
            if (_viewModel.isGone) {
              return _buildMessage('Cette conversation n’existe plus.');
            }
            if (_viewModel.isCardGone) {
              return _buildMessage('Cette fiche n’existe plus.');
            }
            if (_viewModel.hasError) {
              return _buildMessage('Impossible de lire cette conversation.');
            }
            if (_viewModel.isLoading) return _buildLoading(context);
            return constraints.maxWidth >= AppSizes.wideBreakpoint
                ? _buildWide(context, constraints)
                : _buildCompact(context, constraints);
          },
        ),
      ),
    );
  }

  /// Without the header: its title is not known yet.
  Widget _buildLoading(BuildContext context) => const SafeArea(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        BackButton(),
        Expanded(child: Center(child: StatusRing())),
      ],
    ),
  );

  Widget _buildMessage(String message) => Column(
    children: [
      Expanded(
        child: PosterMessage(
          message: message,
          artIndices: _errorFriezeIndices,
          topTrailing: const MessageTopBar(title: 'Tchat'),
          shrinksInLowWindow: true,
        ),
      ),
      PrimaryActionBlock(
        label: 'Retour aux conversations',
        trailing: const Icon(Icons.arrow_back),
        isBottomOfScreen: true,
        onPressed: () => context.go(Routes.chat),
      ),
    ],
  );

  Widget _buildHeader({bool isWideColumn = false}) {
    final cost = _viewModel.cost;
    return ColoredHeader(
      title: _viewModel.title,
      flatColor: ArtPanel.flatColorFor(_artIndex),
      artIndex: _artIndex,
      isWideColumn: isWideColumn,
      bodyMinHeight: AppSizes.artMinSize,
      actions: [
        if (cost != null)
          Semantics(
            label: 'Coût de la conversation : $cost',
            excludeSemantics: true,
            child: HeaderNote(cost),
          ),
      ],
    );
  }

  Widget _buildCompact(BuildContext context, BoxConstraints constraints) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final isLow = constraints.maxHeight < AppSizes.lowWindowHeight;
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: _buildList(
                  hasNotice: isLow,
                  header: KeyedSubtree(key: _headerKey, child: _buildHeader()),
                ),
              ),
              if (!isLow)
                Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: ValueListenableBuilder(
                    valueListenable: _isCollapsed,
                    builder: (context, isCollapsed, _) => AnimatedSwitcher(
                      duration: MediaQuery.disableAnimationsOf(context)
                          ? Duration.zero
                          : AppSizes.motionDuration,
                      switchInCurve: AppSizes.motionCurve,
                      switchOutCurve: AppSizes.motionCurve,
                      child: isCollapsed
                          ? CollapsedBar(
                              key: const ValueKey('collapsed-bar'),
                              title: _viewModel.title,
                              flatColor: ArtPanel.flatColorFor(_artIndex),
                              leading: canPop
                                  ? const BackButton(color: AppColors.onFlat)
                                  : null,
                            )
                          : const SizedBox.shrink(
                              key: ValueKey('no-collapsed-bar'),
                            ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        if (_viewModel.areAnswersInvented && !isLow) _buildNotice(context),
        _buildBottom(constraints),
      ],
    );
  }

  Widget _buildWide(BuildContext context, BoxConstraints constraints) {
    final isLow = constraints.maxHeight < AppSizes.lowWindowHeight;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(isWideColumn: true),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeLeft: true,
            child: Column(
              children: [
                Expanded(
                  child: SafeArea(
                    bottom: false,
                    child: _buildList(hasNotice: isLow),
                  ),
                ),
                if (_viewModel.areAnswersInvented && !isLow)
                  _buildNotice(context),
                _buildBottom(constraints),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBottom(BoxConstraints constraints) {
    final isAnswering = _viewModel.isAnswering;
    final photos = _viewModel.photos;
    final toPrepare = _viewModel.toPrepare;
    final isChoosing = _isChoosingPhotos && _viewModel.canAddPhotos;
    // The second tap of a double tap on "Envoyer" must not stop the answer.
    return TapGuard(
      restartOn: isAnswering,
      child: isAnswering
          ? PrimaryActionBlock(
              label: 'Arrêter',
              trailing: const Icon(Icons.stop_outlined),
              isBottomOfScreen: true,
              onPressed: _viewModel.stop,
            )
          : MessageBar(
              controller: _controller,
              focusNode: _focusNode,
              maxHeight: constraints.maxHeight * AppSizes.messageBarMaxFraction,
              onSend: _viewModel.canSend ? _send : null,
              hasPhotos: photos.isNotEmpty,
              leading: IconButton(
                onPressed: _viewModel.canAddPhotos ? _togglePhotoChoice : null,
                icon: Icon(isChoosing ? Icons.close : Icons.add),
                tooltip: isChoosing ? 'Fermer' : 'Ajouter une photo',
              ),
              above: isChoosing
                  ? ChoiceRow(
                      items: [
                        ChoiceItem(
                          icon: Icons.photo_camera_outlined,
                          label: 'Photo',
                          onPressed: () => _addPhotos(_viewModel.takePhoto),
                        ),
                        ChoiceItem(
                          icon: Icons.photo_library_outlined,
                          label: 'Galerie',
                          onPressed: () => _addPhotos(_viewModel.choosePhotos),
                        ),
                      ],
                    )
                  : photos.isEmpty && toPrepare == 0
                  ? null
                  : PendingPhotos(
                      photos: photos,
                      toPrepare: toPrepare,
                      onRemove: _viewModel.isSending
                          ? null
                          : _viewModel.removePhoto,
                    ),
            ),
    );
  }

  /// In a free trial only.
  Widget _buildNotice(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.page,
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.pageMargin,
          vertical: AppSizes.spaceS,
        ),
        child: SizedBox(
          width: double.infinity,
          child: Text(
            inventedAnswersText,
            style: AppText.small.copyWith(color: colors.ink),
          ),
        ),
      ),
    );
  }

  /// [hasNotice]: with the notice of a free trial at its end, when there is no
  /// room for it below the list.
  Widget _buildList({Widget? header, required bool hasNotice}) {
    if (!_isPlaced.value) _goToEnd();
    final error = _viewModel.actionError;
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: ValueListenableBuilder(
        valueListenable: _isPlaced,
        // The first frame would show another part of the conversation.
        builder: (context, isPlaced, child) =>
            Visibility.maintain(visible: isPlaced, child: child!),
        child: ValueListenableBuilder(
          valueListenable: _viewModel.entries,
          builder: (context, entries, _) => CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(_cacheExtent),
            center: entries.older.isEmpty ? null : _recentKey,
            slivers: [
              if (header != null) SteadySliver(child: header),
              if (entries.older.isNotEmpty)
                _inSafeArea(
                  // Before the center, a list grows upwards.
                  SliverList.builder(
                    itemCount: entries.older.length,
                    itemBuilder: (context, index) => _viewOf(
                      entries.older[entries.older.length - 1 - index],
                    ),
                  ),
                ),
              _inSafeArea(
                key: _recentKey,
                entries.older.isEmpty && entries.recent.isEmpty
                    ? SliverToBoxAdapter(
                        child: _viewModel.cardToSend == null
                            ? _buildIntro(context)
                            : JoinedCard(
                                card: _viewModel.cardToSend!,
                                course: _viewModel.courseToSend!,
                              ),
                      )
                    : SliverList.builder(
                        itemCount: entries.recent.length,
                        findChildIndexCallback: (key) =>
                            entries.recentIndexes[(key as ValueKey).value],
                        itemBuilder: (context, index) =>
                            _viewOf(entries.recent[index]),
                      ),
              ),
              if (error != null)
                _inSafeArea(
                  SliverToBoxAdapter(
                    child: Semantics(
                      liveRegion: true,
                      child: StatusLine(kind: StatusKind.error, label: error),
                    ),
                  ),
                ),
              if (hasNotice && _viewModel.areAnswersInvented)
                _inSafeArea(SliverToBoxAdapter(child: _buildNotice(context))),
              const SliverToBoxAdapter(
                child: SizedBox(height: AppSizes.spaceL),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _viewOf(ChatEntry entry) => _views[entry] ??= ChatEntryView(
    entry,
    key: ValueKey(entry.key),
    onRetry: _retry,
    readPhoto: _viewModel.readPhoto,
  );

  /// In landscape, keeps the text away from the navigation bar and the camera,
  /// which are on the sides.
  static Widget _inSafeArea(Widget sliver, {Key? key}) =>
      SliverSafeArea(key: key, top: false, bottom: false, sliver: sliver);

  Widget _buildIntro(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.pageMargin,
        vertical: AppSizes.spaceXl,
      ),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Posez une question sur vos cours, ou envoyez la photo d’un '
                'exercice.',
                style: AppText.heading.copyWith(color: colors.ink),
              ),
              const SizedBox(height: AppSizes.spaceM),
              Text(
                'L’IA cherche dans vos cours, vos TD et vos annales. Elle ne '
                'modifie rien dans l’app.',
                style: AppText.body.copyWith(color: colors.ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

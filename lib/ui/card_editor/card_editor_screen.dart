import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../domain/models/card_flag.dart';
import '../../domain/models/card_type.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/colored_header.dart';
import '../core/design/message_top_bar.dart';
import '../core/design/poster_message.dart';
import '../core/design/select_row.dart';
import '../core/design/status_line.dart';
import '../core/markdown/math_markdown.dart';
import '../core/snack_bars.dart';
import 'card_editor_view_model.dart';

/// Form to edit a card, with a preview of its text and formulas.
///
/// Opened with push: it closes with the edited card as its result, or null if
/// nothing was saved. Follows template C ("Formulaire ou tâche") in DESIGN.md.
class CardEditorScreen extends StatefulWidget {
  const CardEditorScreen({super.key, required this.cardId, this.subjectId});

  final int cardId;

  /// Subject of the screen that opened this one, for the art and the color.
  /// Null if that screen does not know it.
  final int? subjectId;

  @override
  State<CardEditorScreen> createState() => _CardEditorScreenState();
}

class _CardEditorScreenState extends State<CardEditorScreen> {
  static const String _title = 'Modifier la fiche';

  /// Art used when the subject is not known.
  static const int _defaultArtIndex = 2;

  late final CardEditorViewModel _viewModel;
  final TextEditingController _front = TextEditingController();
  final TextEditingController _back = TextEditingController();
  final TextEditingController _context = TextEditingController();
  final FocusNode _frontFocus = FocusNode();
  final FocusNode _backFocus = FocusNode();
  bool _isPreview = false;

  int get _artIndex => widget.subjectId ?? _defaultArtIndex;

  @override
  void initState() {
    super.initState();
    _viewModel = CardEditorViewModel(
      widget.cardId,
      context.read<CardRepository>(),
    );
    _viewModel.addListener(_fillFields);
  }

  /// Fills the fields once, when the card arrives.
  void _fillFields() {
    if (_viewModel.isLoading) return;
    _viewModel.removeListener(_fillFields);
    _front.text = _viewModel.front;
    _back.text = _viewModel.back;
    _context.text = _viewModel.context;
  }

  @override
  void dispose() {
    _viewModel.dispose();
    _front.dispose();
    _back.dispose();
    _context.dispose();
    _frontFocus.dispose();
    _backFocus.dispose();
    super.dispose();
  }

  void _showPreview(bool isPreview) {
    // Closes the keyboard, which would hide half of the preview.
    if (isPreview) FocusScope.of(context).unfocus();
    setState(() => _isPreview = isPreview);
  }

  Future<void> _save() async {
    if (!_viewModel.hasChanges) return _close();
    final messenger = ScaffoldMessenger.of(context);
    final (:card, :error) = await _viewModel.save();
    if (error != null) return showMessage(messenger, error);
    if (!mounted) return;
    if (card != null) return _close(card);

    // A field was refused: back to the form, on that field.
    final refused = _viewModel.frontError != null
        ? _frontFocus
        : _viewModel.backError != null
        ? _backFocus
        : null;
    if (refused == null) return;
    setState(() => _isPreview = false);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) refused.requestFocus();
    });
  }

  void _close([Object? result]) {
    if (context.canPop()) {
      context.pop(result);
    } else {
      context.go(Routes.cards);
    }
  }

  Future<void> _confirmLeaving() async {
    if (_viewModel.isSaving) return;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Quitter sans enregistrer\u00A0?'),
        content: const Text('Les modifications de la fiche seront perdues.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Rester'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitter'),
          ),
        ],
      ),
    );
    if (leave == true && mounted) _close();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (_viewModel.hasError) {
          return const Scaffold(
            body: PosterMessage(
              shrinksInLowWindow: true,
              message: 'Impossible de lire cette fiche.',
              topTrailing: MessageTopBar(title: _title),
            ),
          );
        }
        return PopScope(
          canPop: !_viewModel.hasChanges && !_viewModel.isSaving,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _confirmLeaving();
          },
          child: LayoutBuilder(builder: _buildLayout),
        );
      },
    );
  }

  Widget _buildLayout(BuildContext context, BoxConstraints constraints) {
    final keyboardHeight = MediaQuery.viewInsetsOf(context).bottom;
    // With little room left (phone held sideways, keyboard), nothing stays
    // fixed: the button and the choice of the view scroll with the form.
    final isLow =
        constraints.maxHeight - keyboardHeight < AppSizes.lowWindowHeight;

    if (constraints.maxWidth >= AppSizes.wideBreakpoint) {
      return Material(
        color: AppColors.of(context).paper,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildHeader(isWideColumn: true),
            Expanded(
              child: _buildScaffold(
                isLow: isLow,
                isWide: true,
                keyboardHeight: keyboardHeight,
              ),
            ),
          ],
        ),
      );
    }
    return _buildScaffold(
      isLow: isLow,
      isWide: false,
      keyboardHeight: keyboardHeight,
    );
  }

  Widget _buildHeader({required bool isWideColumn}) => ColoredHeader(
    title: _title,
    flatColor: ArtPanel.flatColorFor(_artIndex),
    artIndex: _artIndex,
    isWideColumn: isWideColumn,
  );

  Widget _buildScaffold({
    required bool isLow,
    required bool isWide,
    required double keyboardHeight,
  }) {
    final colors = AppColors.of(context);
    final isLoading = _viewModel.isLoading;

    final viewChoice = SelectRow<bool>(
      options: const [(false, 'Modifier'), (true, 'Aperçu')],
      selected: _isPreview,
      onChanged: _showPreview,
    );

    return Scaffold(
      backgroundColor: colors.paper,
      // Behind the status bar: the header scrolls away, its color stays.
      body: ColoredBox(
        color: isWide ? colors.paper : ArtPanel.flatColorFor(_artIndex),
        child: SafeArea(
          left: false,
          right: false,
          bottom: false,
          child: ColoredBox(
            color: colors.paper,
            child: CustomScrollView(
              slivers: [
                if (!isWide)
                  SliverToBoxAdapter(child: _buildHeader(isWideColumn: false)),
                if (isLoading)
                  const SliverFillRemaining(
                    hasScrollBody: false,
                    child: Center(child: StatusRing()),
                  )
                else ...[
                  if (isLow)
                    SliverToBoxAdapter(child: viewChoice)
                  else
                    PinnedHeaderSliver(child: viewChoice),
                  SliverSafeArea(
                    left: !isWide,
                    top: false,
                    bottom: false,
                    sliver: SliverToBoxAdapter(
                      child: _isPreview ? _buildPreview() : _buildForm(),
                    ),
                  ),
                  if (isLow) SliverToBoxAdapter(child: _buildSaveButton()),
                ],
              ],
            ),
          ),
        ),
      ),
      // Here and not in the body, so that the messages are shown above it.
      // The padding keeps it above the keyboard.
      bottomNavigationBar: isLow
          ? null
          : Padding(
              padding: EdgeInsets.only(bottom: keyboardHeight),
              child: _buildSaveButton(),
            ),
    );
  }

  Widget _buildSaveButton() {
    final isSaving = _viewModel.isSaving;
    return PrimaryActionBlock(
      label: 'Enregistrer',
      isBottomOfScreen: true,
      onPressed: _viewModel.isLoading || isSaving ? null : _save,
      trailing: isSaving
          ? StatusRing(
              size: AppSizes.actionIconSize,
              strokeWidth: AppSizes.statusRingStroke,
              color: AppColors.of(context).actionDisabledForeground,
            )
          : const Icon(Icons.check),
    );
  }

  Widget _buildForm() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: AppSizes.spaceL),
        _LabelledField(
          label: 'Question',
          controller: _front,
          focusNode: _frontFocus,
          error: _viewModel.frontError,
          isMarkdown: true,
          onChanged: (value) => _viewModel.front = value,
        ),
        _LabelledField(
          label: 'Réponse',
          controller: _back,
          focusNode: _backFocus,
          error: _viewModel.backError,
          isMarkdown: true,
          onChanged: (value) => _viewModel.back = value,
        ),
        _LabelledField(
          label: 'Contexte (facultatif)',
          controller: _context,
          onChanged: (value) => _viewModel.context = value,
        ),
        _buildChoice(
          label: 'Type',
          options: [
            for (final type in CardType.values) (type, _typeName(type)),
          ],
          selected: _viewModel.type,
          onChanged: (type) => _viewModel.type = type,
        ),
        const SizedBox(height: AppSizes.spaceL),
        _buildChoice(
          label: 'Mention',
          options: [
            for (final flag in CardFlag.values)
              (flag, _flagName(flag) ?? 'Aucune'),
          ],
          selected: _viewModel.flag,
          onChanged: (flag) => _viewModel.flag = flag,
        ),
        const SizedBox(height: AppSizes.spaceXl),
      ],
    );
  }

  Widget _buildChoice<T>({
    required String label,
    required List<(T, String)> options,
    required T selected,
    required ValueChanged<T> onChanged,
  }) {
    final colors = AppColors.of(context);
    final hairline = ColoredBox(
      color: colors.line,
      child: const SizedBox(height: AppSizes.hairline),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.pageMargin,
            AppSizes.spaceNone,
            AppSizes.pageMargin,
            AppSizes.spaceS,
          ),
          child: Text(
            label,
            style: AppText.small.copyWith(color: colors.inkSoft),
          ),
        ),
        hairline,
        SelectRow<T>(
          options: options,
          selected: selected,
          onChanged: onChanged,
        ),
        hairline,
      ],
    );
  }

  /// The whole card, question then answer, with the styles of a review.
  Widget _buildPreview() {
    final colors = AppColors.of(context);
    final secondary = AppText.small.copyWith(color: colors.inkSoft);
    final cardContext = _viewModel.context.trim();
    final flagName = _flagName(_viewModel.flag);

    Widget side(String text, String emptyMessage) => text.trim().isEmpty
        ? Text(emptyMessage, style: secondary)
        : MathMarkdown(text, baseStyle: AppText.reading);

    return Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppSizes.maxReadingWidth + 2 * AppSizes.cardMargin,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.cardMargin,
            vertical: AppSizes.spaceL,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                // One long word: made smaller rather than cut (large text).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    _typeName(_viewModel.type).toUpperCase(),
                    style: AppText.tag.copyWith(color: colors.ink),
                  ),
                ),
              ),
              if (cardContext.isNotEmpty) ...[
                const SizedBox(height: AppSizes.spaceXs),
                Text(cardContext, style: secondary),
              ],
              const SizedBox(height: AppSizes.spaceL),
              side(_viewModel.front, 'La question est vide.'),
              const SizedBox(height: AppSizes.spaceL),
              ColoredBox(
                color: colors.line,
                child: const SizedBox(height: AppSizes.hairline),
              ),
              const SizedBox(height: AppSizes.spaceL),
              side(_viewModel.back, 'La réponse est vide.'),
              if (flagName != null) ...[
                const SizedBox(height: AppSizes.spaceL),
                Text(
                  flagName,
                  style: secondary.copyWith(fontStyle: FontStyle.italic),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static String _typeName(CardType type) => switch (type) {
    CardType.memorize => 'Par cœur',
    CardType.understand => 'Compréhension',
  };

  /// Same words as on the card, or null for [CardFlag.none].
  static String? _flagName(CardFlag flag) => switch (flag) {
    CardFlag.none => null,
    CardFlag.extra => 'Complément ajouté',
    CardFlag.uncertain => 'Lecture incertaine',
  };
}

/// Text field with its name above it (DESIGN.md section 7).
class _LabelledField extends StatelessWidget {
  const _LabelledField({
    required this.label,
    required this.controller,
    required this.onChanged,
    this.focusNode,
    this.error,
    this.isMarkdown = false,
  });

  final String label;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final FocusNode? focusNode;
  final String? error;

  /// Several lines, without automatic corrections: they ruin the formulas.
  final bool isMarkdown;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.pageMargin,
        AppSizes.spaceNone,
        AppSizes.pageMargin,
        AppSizes.spaceL,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.fieldMinHeight,
            maxWidth: AppSizes.maxReadingWidth,
          ),
          // Merged: a screen reader says the name of the field with its text.
          child: MergeSemantics(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppText.small.copyWith(
                    color: error != null ? colors.error : colors.inkSoft,
                  ),
                ),
                TextField(
                  controller: controller,
                  focusNode: focusNode,
                  maxLines: isMarkdown ? null : 1,
                  autocorrect: !isMarkdown,
                  textCapitalization: TextCapitalization.sentences,
                  style: AppText.heading.copyWith(color: colors.ink),
                  decoration: InputDecoration(
                    errorText: error,
                    errorMaxLines: 3,
                    constraints: const BoxConstraints(
                      minHeight: AppSizes.minTouchTarget,
                    ),
                    contentPadding: const EdgeInsets.only(
                      top: AppSizes.spaceXs,
                      bottom: AppSizes.spaceS,
                    ),
                  ),
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

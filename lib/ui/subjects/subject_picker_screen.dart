import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/subject_repository.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/header_layout.dart';
import '../core/design/pick_row.dart';
import '../core/design/poster_message.dart';
import '../core/design/message_top_bar.dart';
import '../core/design/status_line.dart';
import '../core/snack_bars.dart';
import 'subject_name_dialog.dart';
import 'subject_picker_view_model.dart';

/// Lets the user choose a folder in the whole tree: to move a folder or a
/// course, or for a new course.
///
/// Follows template C ("Formulaire ou tâche") in DESIGN.md. Not a route of
/// go_router: it is opened with [open], over the current screen, like a dialog.
class SubjectPickerScreen extends StatefulWidget {
  const SubjectPickerScreen({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.confirmIcon,
    required this.artIndex,
    required this.onConfirm,
    this.initialId,
    this.movedId,
    this.allowsRoot = false,
    this.mustChange = false,
  });

  final String title;
  final String confirmLabel;
  final IconData confirmIcon;
  final int artIndex;

  /// Receives the chosen folder (null: the root). Returns null if it worked:
  /// the screen then closes. Otherwise returns the message to show.
  final Future<String?> Function(int? id) onConfirm;

  // See SubjectPickerViewModel.
  final int? initialId;
  final int? movedId;
  final bool allowsRoot;
  final bool mustChange;

  /// Opens [picker] above the tabs.
  static Future<void> open(BuildContext context, SubjectPickerScreen picker) =>
      Navigator.of(
        context,
        rootNavigator: true,
      ).push(MaterialPageRoute<void>(builder: (_) => picker));

  @override
  State<SubjectPickerScreen> createState() => _SubjectPickerScreenState();
}

class _SubjectPickerScreenState extends State<SubjectPickerScreen> {
  late final SubjectPickerViewModel _viewModel;
  final _initialKey = GlobalKey();
  bool _isSaving = false;
  bool _hasShownSelection = false;

  @override
  void initState() {
    super.initState();
    _viewModel = SubjectPickerViewModel(
      context.read<SubjectRepository>(),
      initialId: widget.initialId,
      movedId: widget.movedId,
      allowsRoot: widget.allowsRoot,
      mustChange: widget.mustChange,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _addFolder() => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Nouveau dossier',
      confirmLabel: 'Créer',
      onConfirm: _viewModel.addInSelection,
    ),
  );

  Future<void> _confirm() async {
    if (_isSaving) return; // Double tap: the first one is enough.
    _isSaving = true;
    final messenger = ScaffoldMessenger.of(context);
    final error = await widget.onConfirm(_viewModel.selectedId);
    _isSaving = false;
    if (error != null) {
      showMessage(messenger, error);
    } else if (mounted && ModalRoute.of(context)!.isActive) {
      // Not active: "back" is already closing it, although it is still mounted.
      // pop would then close the screen under it.
      Navigator.pop(context);
    }
  }

  /// The folder selected at first can be far down: scrolls to it, once.
  void _showSelection() {
    if (_hasShownSelection) return;
    _hasShownSelection = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _initialKey.currentContext;
      if (row == null) return;
      final target = row.findRenderObject()!;
      final list = Scrollable.of(row);
      // In a low window, the header scrolls too (see HeaderLayout). It must
      // move first: moving it sends the list back to its top. This is why
      // Scrollable.ensureVisible, which starts with the list, does not work.
      final page = Scrollable.maybeOf(list.context);
      page?.position.ensureVisible(target, alignment: 0.5);
      list.position.ensureVisible(target, alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        if (_viewModel.hasError) {
          return Scaffold(
            body: PosterMessage(
              shrinksInLowWindow: true,
              message: 'Impossible de lire les dossiers.',
              topTrailing: MessageTopBar(title: widget.title),
            ),
          );
        }
        return HeaderLayout(
          title: widget.title,
          artIndex: widget.artIndex,
          actions: [
            FlatIconButton(
              icon: Icons.create_new_folder_outlined,
              tooltip: 'Nouveau dossier',
              onPressed: _addFolder,
            ),
          ],
          bottomBar: SafeArea(
            top: false,
            bottom: false, // The block itself goes behind the system bar.
            child: PrimaryActionBlock(
              label: widget.confirmLabel,
              trailing: Icon(widget.confirmIcon),
              isBottomOfScreen: true,
              onPressed: _viewModel.canConfirm ? _confirm : null,
            ),
          ),
          child: _viewModel.isLoading
              ? const Center(child: StatusRing())
              : _buildTree(context),
        );
      },
    );
  }

  Widget _buildTree(BuildContext context) {
    final choices = _viewModel.choices;
    final selectedId = _viewModel.selectedId;
    if (choices.isEmpty && !widget.allowsRoot) {
      return SingleChildScrollView(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.pageMargin,
          vertical: AppSizes.spaceXl,
        ),
        child: Text(
          'Aucun dossier pour le moment.\n'
          'Ajoutez-en un avec le bouton en haut à droite.',
          style: AppText.heading.copyWith(color: AppColors.of(context).ink),
        ),
      );
    }
    _showSelection();
    // Not a lazy list: scrolling to a row needs all of them, and there are
    // only a few dozen folders.
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.allowsRoot)
            PickRow(
              key: widget.initialId == null ? _initialKey : null,
              title: 'Aucun dossier parent',
              subtitle: 'À l’accueil, avec les dossiers principaux',
              isSelected: selectedId == null,
              onTap: () => _viewModel.select(null),
            ),
          for (final (:subject, :depth) in choices)
            PickRow(
              key: subject.id == widget.initialId ? _initialKey : null,
              title: subject.name,
              depth: depth,
              isSelected: subject.id == selectedId,
              onTap: () => _viewModel.select(subject.id),
            ),
        ],
      ),
    );
  }
}

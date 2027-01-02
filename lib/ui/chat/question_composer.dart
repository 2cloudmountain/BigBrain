import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/design/app_sizes.dart';
import '../core/design/choice_row.dart';
import '../core/design/message_bar.dart';
import '../core/design/pending_photos.dart';
import 'conversation_view_model.dart';
import 'editing_strip.dart';

/// Where a question is written, with its photos: at the bottom of a
/// conversation, and of the Tchat tab, where it starts a new one.
///
/// The screen must rebuild it when [viewModel] changes.
class QuestionComposer extends StatefulWidget {
  const QuestionComposer({
    super.key,
    required this.viewModel,
    required this.controller,
    required this.focusNode,
    required this.maxHeight,
    required this.onSend,
    this.onPhotosAdded,
    this.onCancelEditing,
  });

  final ConversationViewModel viewModel;
  final TextEditingController controller;
  final FocusNode focusNode;
  final double maxHeight;
  final VoidCallback onSend;

  /// Also called when photos could not be added: see
  /// ConversationViewModel.actionError.
  final VoidCallback? onPhotosAdded;

  /// Only needed where a question can be corrected.
  final VoidCallback? onCancelEditing;

  @override
  State<QuestionComposer> createState() => _QuestionComposerState();
}

class _QuestionComposerState extends State<QuestionComposer> {
  /// Height of what is above the field during a correction, compared with the
  /// highest field: the notice of a trial needs room too.
  static const double _stripFraction = 0.6;

  /// True while "Photo" and "Galerie" are shown.
  bool _isChoosingPhotos = false;

  @override
  void initState() {
    super.initState();
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void didUpdateWidget(QuestionComposer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.focusNode == widget.focusNode) return;
    oldWidget.focusNode.removeListener(_onFocus);
    widget.focusNode.addListener(_onFocus);
  }

  @override
  void dispose() {
    widget.focusNode.removeListener(_onFocus);
    super.dispose();
  }

  /// The user writes, or corrects a question: the choices would take the room
  /// of the keyboard, or hide the photos of the question.
  void _onFocus() {
    if (widget.focusNode.hasFocus && _isChoosingPhotos) {
      setState(() => _isChoosingPhotos = false);
    }
  }

  void _send() {
    setState(() => _isChoosingPhotos = false);
    // The keyboard would hide the answer.
    widget.focusNode.unfocus();
    widget.onSend();
  }

  void _togglePhotoChoice() {
    // The keyboard would leave no room for the choices.
    if (!_isChoosingPhotos) widget.focusNode.unfocus();
    setState(() => _isChoosingPhotos = !_isChoosingPhotos);
  }

  Future<void> _addPhotos(Future<void> Function() add) async {
    final onPhotosAdded = widget.onPhotosAdded;
    setState(() => _isChoosingPhotos = false);
    await add();
    onPhotosAdded?.call();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final photos = viewModel.photos;
    final toPrepare = viewModel.toPrepare;
    final isChoosing = _isChoosingPhotos && viewModel.canAddPhotos;
    final Widget? attachments = isChoosing
        ? ChoiceRow(
            items: [
              ChoiceItem(
                icon: Icons.photo_camera_outlined,
                label: 'Photo',
                onPressed: () => _addPhotos(viewModel.takePhoto),
              ),
              ChoiceItem(
                icon: Icons.photo_library_outlined,
                label: 'Galerie',
                onPressed: () => _addPhotos(viewModel.choosePhotos),
              ),
            ],
          )
        : photos.isEmpty && toPrepare == 0
        ? null
        : PendingPhotos(
            photos: photos,
            toPrepare: toPrepare,
            shownTurns: viewModel.shownTurns,
            onTurn: viewModel.isSending ? null : viewModel.turnPhoto,
            onRemove: viewModel.isSending ? null : viewModel.removePhoto,
          );
    return MessageBar(
      controller: widget.controller,
      focusNode: widget.focusNode,
      maxHeight: widget.maxHeight,
      onSend: viewModel.canSend ? _send : null,
      onStop: viewModel.isAnswering ? viewModel.stop : null,
      hasPhotos: photos.isNotEmpty,
      leading: IconButton(
        onPressed: viewModel.canAddPhotos ? _togglePhotoChoice : null,
        icon: Icon(isChoosing ? Icons.close : Icons.add),
        tooltip: isChoosing ? 'Fermer' : 'Ajouter une photo',
      ),
      above: !viewModel.isEditing
          ? attachments
          // Scrolls in a low window: the field must stay visible.
          : ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: math.max(
                  AppSizes.minTouchTarget,
                  widget.maxHeight * _stripFraction,
                ),
              ),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    EditingStrip(
                      deletesMore: viewModel.isEditingOlderQuestion,
                      onCancel: viewModel.isSending
                          ? null
                          : widget.onCancelEditing,
                    ),
                    ?attachments,
                  ],
                ),
              ),
            ),
    );
  }
}

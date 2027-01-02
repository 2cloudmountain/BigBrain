import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/ai_exception.dart';
import '../../domain/models/chat_message.dart';
import '../../routing/router.dart';
import '../core/ai_error_message.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/question_block.dart';
import '../core/design/reading_row.dart';
import '../core/design/status_line.dart';
import '../core/document_kind_name.dart';
import '../core/leave_guard.dart';
import '../core/markdown/math_markdown.dart';
import 'chat_photo.dart';
import 'chat_texts.dart';
import 'conversation_entries.dart';

/// Draws one [ChatEntry].
class ChatEntryView extends StatelessWidget {
  const ChatEntryView(
    this.entry, {
    super.key,
    required this.onRetry,
    required this.onEdit,
    required this.canEdit,
    required this.readPhoto,
  });

  final ChatEntry entry;

  /// Receives the id of the answer.
  final ValueChanged<String> onRetry;

  /// Receives the id of the question.
  final ValueChanged<String> onEdit;
  final ValueListenable<bool> canEdit;
  final ReadPhoto readPhoto;

  @override
  Widget build(BuildContext context) => switch (entry) {
    QuestionEntry(
      :final text,
      :final photos,
      :final lostPhotos,
      :final attachedCourse,
    ) =>
      Padding(
        padding: const EdgeInsets.only(top: AppSizes.spaceL),
        child: QuestionBlock(
          text,
          photos: photos.isEmpty
              ? null
              : QuestionPhotos(photos, read: readPhoto),
          notes: [
            if (lostPhotos > 0) lostPhotosText(lostPhotos),
            if (attachedCourse != null) attachedCardLabel(attachedCourse),
          ],
          // Always there: nothing moves when an answer starts or ends.
          action: ValueListenableBuilder(
            valueListenable: canEdit,
            builder: (context, canEdit, _) => IconButton(
              onPressed: canEdit ? () => onEdit(entry.messageId) : null,
              color: AppColors.of(context).inkSoft,
              icon: const Icon(Icons.edit_outlined),
              tooltip: 'Modifier la question',
            ),
          ),
        ),
      ),
    SummaryMarkEntry() => const _SummaryMark(),
    AnswerBlockEntry(:final index, :final text) => _readingColumn(
      padding: EdgeInsets.fromLTRB(
        AppSizes.pageMargin,
        // Then the space MathMarkdown leaves between two blocks.
        index == 0 ? AppSizes.spaceL : AppSizes.spaceM,
        AppSizes.pageMargin,
        AppSizes.spaceNone,
      ),
      child: MathMarkdown(text),
    ),
    StatusEntry(:final status) => Semantics(
      liveRegion: true,
      child: StatusLine(label: chatStatusText(status)),
    ),
    DocumentsEntry(:final documents) => _readingColumn(
      child: _Documents(documents),
    ),
    final EndEntry end => _readingColumn(child: _End(end, onRetry: onRetry)),
    CostEntry(:final text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSizes.pageMargin,
        AppSizes.spaceM,
        AppSizes.pageMargin,
        AppSizes.spaceS,
      ),
      child: Text(
        text,
        semanticsLabel: 'Coût de la réponse : $text',
        style: AppText.label.copyWith(color: AppColors.of(context).inkSoft),
      ),
    ),
  };

  static Widget _readingColumn({
    EdgeInsetsGeometry padding = EdgeInsets.zero,
    required Widget child,
  }) => Padding(
    padding: padding,
    child: Align(
      alignment: Alignment.topLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
        child: child,
      ),
    ),
  );
}

/// Where the summary for the AI stops.
class _SummaryMark extends StatelessWidget {
  const _SummaryMark();

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: AppSizes.spaceL),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border.symmetric(
            horizontal: BorderSide(
              color: colors.line,
              width: AppSizes.hairline,
            ),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.pageMargin,
            vertical: AppSizes.spaceM,
          ),
          // Align: the list imposes its width, a maximum alone is ignored.
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.maxReadingWidth,
              ),
              child: Text(
                'Pour l’IA, les messages au-dessus sont résumés. Vous pouvez '
                'toujours les relire ici.',
                style: AppText.small.copyWith(color: colors.inkSoft),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The documents that the AI read. A deleted one is only named.
class _Documents extends StatelessWidget {
  const _Documents(this.documents);

  final List<DocumentLink> documents;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.pageMargin,
            AppSizes.spaceL,
            AppSizes.pageMargin,
            AppSizes.spaceS,
          ),
          child: Semantics(
            header: true,
            child: Text(
              'Cours utilisés',
              style: AppText.small.copyWith(color: colors.inkSoft),
            ),
          ),
        ),
        ColoredBox(
          color: colors.line,
          child: const SizedBox(height: AppSizes.hairline),
        ),
        for (final document in documents) _buildRow(context, document),
      ],
    );
  }

  Widget _buildRow(BuildContext context, DocumentLink document) {
    final id = document.courseId;
    final kind = document.kind;
    final details = [
      if (id == null) 'Supprimé',
      if (kind != null) documentKindName(kind),
      ?document.subject,
    ];
    return ReadingRow(
      title: document.title,
      subtitle: details.isEmpty ? null : details.join(', '),
      showBottomHairline: true,
      // push: "back" returns to the conversation.
      onTap: id == null ? null : () => context.push(Routes.document(id)),
      trailing: id == null ? null : const Icon(Icons.chevron_right),
    );
  }
}

/// Why the answer did not end well, and what can be done. Stopping it is not an
/// error.
class _End extends StatelessWidget {
  const _End(this.entry, {required this.onRetry});

  final EndEntry entry;
  final ValueChanged<String> onRetry;

  static const _isPaid = 'Réessayer est un nouvel appel payant.';

  @override
  Widget build(BuildContext context) {
    final canRetry = entry.canRetry;
    final errorKind = entry.errorKind;
    final isKeyProblem =
        errorKind == AiErrorKind.missingKey ||
        errorKind == AiErrorKind.invalidKey;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        switch (entry.state) {
          AnswerState.stopped => ReadingRow(
            title: 'Réponse arrêtée',
            subtitle: canRetry ? _isPaid : null,
          ),
          AnswerState.failed => StatusLine(
            kind: StatusKind.error,
            label: aiErrorMessage(
              AiException(errorKind ?? AiErrorKind.unexpected),
              isChat: true,
            ),
            subtitle: canRetry && !isKeyProblem ? _isPaid : null,
          ),
          _ => StatusLine(
            kind: StatusKind.error,
            label: 'Réponse interrompue',
            subtitle: canRetry
                ? 'Vérifiez la connexion Internet. $_isPaid'
                : null,
          ),
        },
        if (canRetry && isKeyProblem)
          _buildAction(
            icon: Icons.settings_outlined,
            label: 'Ouvrir les réglages',
            onPressed: () => _openSettings(context),
          ),
        if (canRetry)
          _buildAction(
            icon: Icons.refresh,
            label: 'Réessayer',
            onPressed: () => onRetry(entry.messageId),
          ),
      ],
    );
  }

  /// go closes the conversation: the question being written would be lost.
  static Future<void> _openSettings(BuildContext context) async {
    if (!await LeaveGuard.confirmLeavingAll() || !context.mounted) return;
    context.go(Routes.settings);
  }

  Widget _buildAction({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) => Align(
    alignment: Alignment.centerLeft,
    child: TextButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: AppSizes.iconSize),
      label: Text(label),
      style: TextButton.styleFrom(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.pageMargin,
          vertical: AppSizes.spaceS,
        ),
      ),
    ),
  );
}

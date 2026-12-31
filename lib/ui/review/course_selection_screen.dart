import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/review_counts.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/check_row.dart';
import '../core/design/header_layout.dart';
import '../core/design/message_top_bar.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import 'course_selection_view_model.dart';
import 'review_texts.dart';

/// Lets the user pick several courses of one folder, or of the folders inside
/// it, and review them together.
///
/// Follows template C ("Formulaire ou tâche") in DESIGN.md: header of the
/// subject, rows to check on paper, main action at the very bottom.
class CourseSelectionScreen extends StatefulWidget {
  const CourseSelectionScreen({
    super.key,
    required this.subjectId,
    this.clock = DateTime.now,
  });

  final int subjectId;

  /// Clock passed to [CourseSelectionViewModel].
  final DateTime Function() clock;

  @override
  State<CourseSelectionScreen> createState() => _CourseSelectionScreenState();
}

class _CourseSelectionScreenState extends State<CourseSelectionScreen> {
  static const String _title = 'Choisir des cours';

  late final CourseSelectionViewModel _viewModel;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _viewModel = CourseSelectionViewModel(
      widget.subjectId,
      context.read<CourseRepository>(),
      context.read<CardRepository>(),
      context.read<SettingsRepository>(),
      context.read<SubjectRepository>(),
      clock: widget.clock,
    );
    _lifecycleListener = AppLifecycleListener(
      onResume: _viewModel.refreshIfDayChanged,
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  // push: closing the session returns here, with the counts up to date.
  Future<void> _startReview() async {
    await context.push(
      Routes.reviewCourses(widget.subjectId, _viewModel.selectedCourseIds),
    );
    // The session may have gone past 4 in the morning.
    if (mounted) _viewModel.refreshIfDayChanged();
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
              message: 'Impossible de lire les cours.',
              topTrailing: MessageTopBar(title: _title),
            ),
          );
        }
        final sessionSize = _viewModel.sessionSize;
        return HeaderLayout(
          title: _title,
          artIndex: widget.subjectId,
          bottomBar: SafeArea(
            top: false,
            bottom: false, // The block itself goes behind the system bar.
            child: PrimaryActionBlock(
              label: switch (sessionSize) {
                0 => 'Réviser',
                1 => 'Réviser 1 fiche',
                _ => 'Réviser $sessionSize fiches',
              },
              trailing: const Icon(Icons.school_outlined),
              isBottomOfScreen: true,
              onPressed: sessionSize == 0 ? null : _startReview,
            ),
          ),
          child: _viewModel.isLoading
              ? const Center(child: StatusRing())
              : _buildList(),
        );
      },
    );
  }

  Widget _buildList() {
    final colors = AppColors.of(context);
    return CustomScrollView(
      slivers: [
        if (_viewModel.courses.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.pageMargin,
                vertical: AppSizes.spaceXl,
              ),
              child: Text(
                'Aucun cours dans ce dossier.',
                style: AppText.heading.copyWith(color: colors.ink),
              ),
            ),
          ),
        if (_viewModel.isNewCardLimitReached)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(AppSizes.pageMargin),
              child: Text(
                '$newCardLimitReachedText $newCardLimitHintText',
                style: AppText.body.copyWith(color: colors.ink),
              ),
            ),
          ),
        for (final (:path, :courses) in _viewModel.groups) ...[
          if (_viewModel.hasSubfolders)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pageMargin,
                  AppSizes.spaceL,
                  AppSizes.pageMargin,
                  AppSizes.spaceS,
                ),
                child: Semantics(
                  header: true,
                  child: Text(
                    path,
                    style: AppText.heading.copyWith(color: colors.ink),
                  ),
                ),
              ),
            ),
          SliverList.builder(
            itemCount: courses.length,
            itemBuilder: (context, index) {
              final course = courses[index];
              return CheckRow(
                title: course.title,
                subtitle: _countsLabel(_viewModel.countsOf(course.id)),
                isChecked: _viewModel.isSelected(course.id),
                onChanged: (value) => _viewModel.setSelected(course.id, value),
              );
            },
          ),
        ],
      ],
    );
  }

  /// "3 à revoir, 15 nouvelles".
  static String _countsLabel(CourseReviewCounts counts) {
    final (:due, :newCards) = counts;
    if (due == 0 && newCards == 0) return 'Rien à réviser';
    return [
      if (due > 0) '$due à revoir',
      if (newCards > 0) newCards == 1 ? '1 nouvelle' : '$newCards nouvelles',
    ].join(', ');
  }
}

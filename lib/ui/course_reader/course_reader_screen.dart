import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../routing/router.dart';
import '../core/markdown/math_markdown.dart';
import 'course_reader_view_model.dart';

/// Shows one course: its Markdown text with the formulas.
class CourseReaderScreen extends StatefulWidget {
  const CourseReaderScreen({super.key, required this.courseId});

  /// Id of the course shown (taken from the path by the router).
  final int courseId;

  @override
  State<CourseReaderScreen> createState() => _CourseReaderScreenState();
}

class _CourseReaderScreenState extends State<CourseReaderScreen> {
  late final CourseReaderViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = CourseReaderViewModel(
      widget.courseId,
      context.read<CourseRepository>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final course = _viewModel.course;
        return Scaffold(
          appBar: AppBar(
            title: Text(course?.title ?? 'Cours'),
            actions: [
              IconButton(
                // Disabled until the course is loaded (or if loading failed).
                onPressed: course == null
                    ? null
                    : () => context.go(
                        Routes.courseCards(course.subjectId, course.id),
                      ),
                icon: const Icon(Icons.style_outlined),
                tooltip: 'Fiches de ce cours',
              ),
            ],
          ),
          // In landscape, keeps the text away from the navigation bar and the
          // camera, which are on the sides.
          body: SafeArea(top: false, bottom: false, child: _buildBody()),
        );
      },
    );
  }

  /// One of the 3 states: loading, error, course.
  Widget _buildBody() {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final course = _viewModel.course;
    if (_viewModel.hasError || course == null) {
      return const Center(child: Text('Impossible de lire ce cours.'));
    }
    // A course is long: the whole text scrolls up and down.
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      child: MathMarkdown(course.content),
    );
  }
}

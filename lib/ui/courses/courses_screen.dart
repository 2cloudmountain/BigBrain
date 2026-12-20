import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../routing/router.dart';
import 'courses_view_model.dart';

/// Courses of one subject (opened by tapping a subject).
///
/// Keep the constructor as it is: the router (lib/routing/router.dart)
/// calls it with the id taken from the path.
class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key, required this.subjectId});

  /// Id of the subject whose courses are shown.
  final int subjectId;

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  late final CoursesViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    // Inside the State, the constructor's values are reached with widget.
    _viewModel = CoursesViewModel(
      widget.subjectId,
      context.read<CourseRepository>(),
      context.read<SubjectRepository>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // The whole Scaffold is in the ListenableBuilder: the title (subject's
    // name) and the body both depend on the ViewModel.
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        // ?? : if subjectName is null (not arrived yet), use 'Cours'.
        appBar: AppBar(title: Text(_viewModel.subjectName ?? 'Cours')),
        body: _buildBody(),
      ),
    );
  }

  /// One of the 4 states: loading, error, empty, list.
  Widget _buildBody() {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_viewModel.hasError) {
      return const Center(child: Text('Impossible de lire les cours.'));
    }
    final courses = _viewModel.courses;
    if (courses.isEmpty) {
      return const Center(child: Text('Aucun cours dans cette matière.'));
    }
    return ListView.builder(
      itemCount: courses.length,
      itemBuilder: (context, index) => ListTile(
        leading: const Icon(Icons.article_outlined),
        title: Text(courses[index].title),
        // go (not push), as for the subjects: the reader is a sub-route.
        onTap: () => context.go(
          Routes.courseReader(widget.subjectId, courses[index].id),
        ),
      ),
    );
  }
}

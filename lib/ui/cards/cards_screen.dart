import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';
import '../../routing/router.dart';
import 'cards_view_model.dart';

/// Cards tab: lets the user pick a subject or a course to browse its cards.
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  late final CardsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = CardsViewModel(
      context.read<SubjectRepository>(),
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
    return Scaffold(
      appBar: AppBar(title: const Text('Fiches')),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _buildBody(),
      ),
    );
  }

  /// One of the 4 states: loading, error, empty, list.
  Widget _buildBody() {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_viewModel.hasError) {
      return const Center(child: Text('Impossible de lire les fiches.'));
    }
    final subjects = _viewModel.subjects;
    if (subjects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            "Aucune matière. Créez-en une dans l'onglet Cours.",
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      itemCount: subjects.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: FilledButton.icon(
              // push (not go): /review is outside the tab shell, so the bottom
              // bar hides during the session and closing it returns here.
              onPressed: () => context.push(Routes.review),
              icon: const Icon(Icons.school_outlined),
              label: const Text('Réviser tout'),
            ),
          );
        }
        return _buildSubjectTile(subjects[index - 1]);
      },
    );
  }

  Widget _buildSubjectTile(Subject subject) {
    final courses = _viewModel.coursesOf(subject.id);
    return ExpansionTile(
      // Keeps this tile's open/closed state when scrolling or switching tabs.
      key: PageStorageKey<int>(subject.id),
      leading: const Icon(Icons.folder_outlined),
      title: Text(subject.name),
      children: [
        ListTile(
          leading: const Icon(Icons.school_outlined),
          title: const Text('Réviser cette matière'),
          // push (not go): review opens full-screen above the tab bar.
          onTap: () => context.push(Routes.reviewSubject(subject.id)),
        ),
        ListTile(
          leading: const Icon(Icons.style_outlined),
          title: const Text('Toutes les fiches de la matière'),
          // go (not push): Browse is a sub-route of /cards, so the bottom bar
          // stays visible and "back" returns here.
          onTap: () => context.go(Routes.browseSubject(subject.id)),
        ),
        for (final course in courses)
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: Text(course.title),
            onTap: () => context.go(Routes.browseCourse(course.id)),
          ),
      ],
    );
  }
}

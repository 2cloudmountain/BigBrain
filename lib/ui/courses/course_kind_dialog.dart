import 'package:material_ui/material_ui.dart';

import '../../domain/models/course_summary.dart';
import '../../domain/models/document_kind.dart';
import '../core/design/choice_dialog.dart';
import '../core/document_kind_name.dart';

/// Asks what [course] is. Closes with the chosen kind, or null.
class CourseKindDialog extends StatelessWidget {
  const CourseKindDialog(this.course, {super.key});

  final CourseSummary course;

  @override
  Widget build(BuildContext context) => ChoiceDialog<DocumentKind>(
    title: 'Type de document',
    detail:
        'Le texte et les fiches de «\u00A0${course.title}\u00A0» ne changent '
        'pas.',
    selected: course.kind,
    choices: [
      for (final kind in DocumentKind.values)
        (
          value: kind,
          icon: switch (kind) {
            DocumentKind.course => Icons.menu_book_outlined,
            DocumentKind.exam => Icons.history_edu_outlined,
            DocumentKind.exercises => Icons.assignment_outlined,
          },
          title: documentKindName(kind),
          subtitle: switch (kind) {
            DocumentKind.course => 'Définitions, théorèmes, exemples',
            DocumentKind.exam => 'Sujet d’examen ou de contrôle',
            DocumentKind.exercises => 'Feuille d’exercices',
          },
        ),
    ],
  );
}

import 'package:material_ui/material_ui.dart';

import '../../domain/models/course_summary.dart';
import '../core/design/app_colors.dart';
import '../core/design/reading_row.dart';

/// Reopens the last course read, at the top of the screens of the Courses tab
/// (DESIGN.md section 7, "Reprendre").
class ResumeRow extends StatelessWidget {
  const ResumeRow({super.key, required this.course, required this.onTap});

  final CourseSummary course;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: ReadingRow(
      overline: 'Reprendre',
      title: course.title,
      trailing: const Icon(Icons.chevron_right),
      backgroundColor: AppColors.of(context).paper,
      showBottomHairline: true,
      onTap: onTap,
    ),
  );
}

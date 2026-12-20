import 'package:material_ui/material_ui.dart';

/// New course screen (placeholder). Later (step 3.4): pick the photos or
/// the PDF, start the generation and follow its progress.
class NewCourseScreen extends StatelessWidget {
  const NewCourseScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // No need to add a back arrow: the AppBar shows it automatically when
    // there is a screen below in the stack.
    return Scaffold(
      appBar: AppBar(title: const Text('Nouveau cours')),
      body: const Center(
        child: Text(
          'Ici, vous pourrez ajouter les photos ou le PDF d’un cours.',
        ),
      ),
    );
  }
}

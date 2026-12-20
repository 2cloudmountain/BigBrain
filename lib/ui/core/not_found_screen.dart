import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../routing/router.dart';

/// Shown by the router when an address matches no screen, or when its
/// number (subject, course) is not valid. Without it, go_router would show
/// its own page, in English.
class NotFoundScreen extends StatelessWidget {
  const NotFoundScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Page introuvable')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Cette page n’existe pas.'),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => context.go(Routes.courses),
              child: const Text('Retour aux matières'),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:material_ui/material_ui.dart';

/// Cards tab (placeholder). Later: the cards to review and the session.
class CardsScreen extends StatelessWidget {
  const CardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fiches')),
      body: const Center(child: Text('Aucune fiche à réviser.')),
    );
  }
}

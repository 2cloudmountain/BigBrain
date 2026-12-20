import 'package:material_ui/material_ui.dart';

/// Settings tab (placeholder).
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: ListView(
        children: const [
          ListTile(
            leading: Icon(Icons.key),
            title: Text('Clé API'),
            subtitle: Text('Non configurée'),
          ),
        ],
      ),
    );
  }
}

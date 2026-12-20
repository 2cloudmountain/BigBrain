import 'package:material_ui/material_ui.dart';

import 'routing/router.dart';
import 'ui/core/theme.dart';

/// Root of the application.
///
/// StatelessWidget: this widget has no changing state. It only describes
/// which app to build (themes + router).
class BigBrainApp extends StatelessWidget {
  const BigBrainApp({super.key});

  @override
  Widget build(BuildContext context) {
    // MaterialApp.router (instead of MaterialApp): navigation is handled by
    // the go_router router instead of a fixed "home" page.
    return MaterialApp.router(
      title: 'BigBrain',
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      // ThemeMode.system: light or dark depending on the phone's setting.
      themeMode: ThemeMode.system,
      // The texts that Flutter writes itself (tooltips like "Back",
      // Copy / Paste menu...) in French. The translations come with
      // material_ui: no package to add.
      locale: const Locale('fr'),
      supportedLocales: const [Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      routerConfig: router,
    );
  }
}

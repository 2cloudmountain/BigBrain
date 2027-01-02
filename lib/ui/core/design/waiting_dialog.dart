import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app_sizes.dart';
import 'status_line.dart';

/// Blocks the whole app during a short work that replaces what the screens show
/// ("Boîte d’attente" in DESIGN.md, section 7).
///
/// Nothing the user does closes it, not even "back": only the end of the work.
class WaitingDialog extends StatelessWidget {
  const WaitingDialog._(this._label);

  final String _label;

  static int _shown = 0;

  /// True while the app is blocked. What does not come from a tap on the
  /// screen (a notification) must then open nothing: it would be above.
  static bool get isShown => _shown > 0;

  /// Shows [label] until the end of [work], even if it throws.
  static Future<T> during<T>(
    BuildContext context,
    String label,
    Future<T> Function() work,
  ) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    // Kept, to remove this route and no other.
    final route = DialogRoute<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => WaitingDialog._(label),
    );
    _shown++;
    unawaited(navigator.push(route));
    try {
      return await work();
    } finally {
      _shown--;
      if (route.isActive) navigator.removeRoute(route);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    child: Dialog(
      constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
      // A screen reader says it when it opens.
      child: Semantics(
        scopesRoute: true,
        namesRoute: true,
        explicitChildNodes: true,
        label: _label,
        // Large text on a small phone.
        child: SingleChildScrollView(child: StatusLine(label: _label)),
      ),
    ),
  );
}

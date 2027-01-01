import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

import 'app_sizes.dart';

/// A dialog where the user types something ("Boîte de saisie" in DESIGN.md,
/// section 7).
///
/// An AlertDialog keeps its buttons fixed at the bottom: over the keyboard of a
/// phone held sideways, they take all the room. With so little room, they
/// scroll here with the rest, and the field stays visible when the keyboard
/// opens. Otherwise, it is exactly an AlertDialog.
class TextFieldDialog extends StatefulWidget {
  const TextFieldDialog({
    super.key,
    required this.title,
    required this.above,
    required this.field,
    required this.actions,
  });

  final String title;

  /// Over the field: its name, or an explanation.
  final Widget above;

  final TextField field;

  final List<Widget> actions;

  @override
  State<TextFieldDialog> createState() => _TextFieldDialogState();
}

class _TextFieldDialogState extends State<TextFieldDialog> {
  final _fieldKey = GlobalKey();
  final _actionsKey = GlobalKey();
  double? _viewport;

  /// The keyboard opens over several frames: a field that was visible at the
  /// first one may not be at the last one.
  bool _onMetrics(ScrollMetricsNotification notification) {
    // depth 0: the dialog, not the text inside the field.
    if (notification.depth != 0) return false;
    final before = _viewport;
    final now = _viewport = notification.metrics.viewportDimension;
    if (before == null || now < before) {
      // The field last: it wins if there is no room for the buttons too.
      for (final key in [_actionsKey, _fieldKey]) {
        key.currentContext?.findRenderObject()?.showOnScreen();
      }
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = DialogTheme.of(context);
    final isLow =
        MediaQuery.sizeOf(context).height -
            MediaQuery.viewInsetsOf(context).bottom <
        AppSizes.lowWindowHeight;
    // As AlertDialog does: narrower margins around a large text.
    const reference = 14.0;
    final textScale =
        MediaQuery.textScalerOf(context).scale(reference) / reference;
    final margin = lerpDouble(
      AppSizes.dialogPadding,
      AppSizes.dialogPadding / 3,
      (textScale - 1).clamp(0, 1),
    )!;

    return NotificationListener<ScrollMetricsNotification>(
      onNotification: _onMetrics,
      child: AlertDialog(
        scrollable: true,
        title: Text(widget.title),
        contentPadding: const EdgeInsets.only(top: AppSizes.dialogContentTop),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                margin,
                AppSizes.spaceNone,
                margin,
                AppSizes.dialogPadding,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  widget.above,
                  KeyedSubtree(key: _fieldKey, child: widget.field),
                ],
              ),
            ),
            if (isLow)
              Padding(
                key: _actionsKey,
                padding:
                    theme.actionsPadding ??
                    const EdgeInsets.all(AppSizes.dialogPadding),
                child: OverflowBar(
                  alignment: MainAxisAlignment.end,
                  spacing: AppSizes.spaceS,
                  overflowAlignment: OverflowBarAlignment.end,
                  children: widget.actions,
                ),
              ),
          ],
        ),
        actions: isLow ? null : widget.actions,
      ),
    );
  }
}

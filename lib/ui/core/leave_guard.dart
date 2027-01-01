import 'package:material_ui/material_ui.dart';

/// Protects the work of a screen (pages not sent, card being edited, question
/// not sent): leaving it with "back" asks a question first, if [onLeave] is
/// given.
///
/// Another screen can be above it, opened by a notification. Before replacing
/// all the screens with go, that one must call [confirmLeavingAll].
class LeaveGuard extends StatefulWidget {
  const LeaveGuard({
    super.key,
    required this.hasWorkToLose,
    required this.confirmLeaving,
    this.onLeave,
    required this.child,
  });

  final bool hasWorkToLose;

  /// Asks the user. Returns true if they accept to lose the work.
  final Future<bool> Function() confirmLeaving;

  /// Closes the screen, after "back" and a yes. null: "back" loses the work
  /// without a question, and only what closes all the screens asks.
  final VoidCallback? onLeave;

  final Widget child;

  /// The guards of the screens now open, the oldest first.
  static final _open = <_LeaveGuardState>[];

  /// True if one of the open screens, even hidden, has work to lose.
  static bool get isWorkOpen => _open.any((guard) => guard._hasWork);

  /// True if "back" would now lose work without a question.
  static bool get losesWorkOnBack => _open.any(
    (guard) =>
        guard._hasWork &&
        guard.widget.onLeave == null &&
        (ModalRoute.of(guard.context)?.isCurrent ?? false),
  );

  /// Asks the question of each open screen that has work to lose, starting
  /// with the one in front. False as soon as the user refuses.
  static Future<bool> confirmLeavingAll() async {
    // A copy: the list could change during the questions.
    for (final guard in _open.reversed.toList()) {
      if (!guard.mounted || !guard._hasWork) continue;
      if (!await guard.widget.confirmLeaving()) return false;
    }
    return true;
  }

  @override
  State<LeaveGuard> createState() => _LeaveGuardState();
}

class _LeaveGuardState extends State<LeaveGuard> {
  bool get _hasWork => widget.hasWorkToLose;

  @override
  void initState() {
    super.initState();
    LeaveGuard._open.add(this);
  }

  @override
  void dispose() {
    LeaveGuard._open.remove(this);
    super.dispose();
  }

  Future<void> _askThenLeave() async {
    if (await widget.confirmLeaving() && mounted) widget.onLeave?.call();
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_hasWork || widget.onLeave == null,
    onPopInvokedWithResult: (didPop, _) {
      // Without onLeave, another PopScope of the screen refused.
      if (!didPop && widget.onLeave != null) _askThenLeave();
    },
    child: widget.child,
  );
}

import 'package:material_ui/material_ui.dart';

/// Ignores the taps on [child] for a short moment after it appears.
///
/// Useful when buttons replace others at the same place: without it, the
/// second tap of a double tap lands on a button that the user has not seen.
/// Give it a new key each time the buttons change, to start again. If [child]
/// must keep its state (an animation, for example), change [restartOn] instead.
class TapGuard extends StatefulWidget {
  const TapGuard({super.key, this.restartOn, required this.child});

  /// Longer than the time between the two taps of a double tap (300 ms).
  static const delay = Duration(milliseconds: 350);

  /// The taps are ignored again each time this value changes.
  final Object? restartOn;

  final Widget child;

  @override
  State<TapGuard> createState() => _TapGuardState();
}

class _TapGuardState extends State<TapGuard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: TapGuard.delay,
      // preserve: keeps the full delay even if the user has switched off the
      // animations of the phone.
      animationBehavior: AnimationBehavior.preserve,
    )..forward();
  }

  @override
  void didUpdateWidget(TapGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.restartOn != oldWidget.restartOn) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      // child is given apart, so it is not rebuilt at each frame.
      builder: (context, child) =>
          AbsorbPointer(absorbing: !_controller.isCompleted, child: child),
      child: widget.child,
    );
  }
}

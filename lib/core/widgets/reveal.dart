import 'package:material_ui/material_ui.dart';

import '../theme/app_motion.dart';

// Content of a list or column that grows and fades in when [child] is set, and shrinks and fades away when it is null.
class Reveal extends StatelessWidget {
  const Reveal({super.key, required this.child});

  final Widget? child;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    // The old content stays until it has shrunk away, and must not take taps.
    ignoring: child == null,
    child: AnimatedSwitcher(
      duration: AppMotion.of(context, AppMotion.slide),
      switchInCurve: AppMotion.curve,
      switchOutCurve: AppMotion.curve.flipped,
      transitionBuilder: (child, animation) => SizeTransition(
        sizeFactor: animation,
        alignment: Alignment.topCenter,
        child: FadeTransition(opacity: animation, child: child),
      ),
      child: child,
    ),
  );
}

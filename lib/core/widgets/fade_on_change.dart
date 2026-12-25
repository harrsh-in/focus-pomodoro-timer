import 'package:material_ui/material_ui.dart';

import '../theme/app_motion.dart';

// Fades [child] in again each time [value] changes, so new content does not snap into place. The child keeps its state, and the old content is never drawn next to the new one.
class FadeOnChange extends StatefulWidget {
  const FadeOnChange({super.key, required this.value, required this.child});

  final Object? value;
  final Widget child;

  @override
  State<FadeOnChange> createState() => _FadeOnChangeState();
}

class _FadeOnChangeState extends State<FadeOnChange>
    with SingleTickerProviderStateMixin {
  // Flutter cuts this to a single frame with reduced motion.
  late final _controller = AnimationController(
    vsync: this,
    duration: AppMotion.slide,
    value: 1,
  );
  late final _opacity = CurvedAnimation(
    parent: _controller,
    curve: AppMotion.curve,
  );

  @override
  void didUpdateWidget(FadeOnChange oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _opacity.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _opacity, child: widget.child);
}

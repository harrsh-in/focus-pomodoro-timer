import 'package:material_ui/material_ui.dart';

import '../platform/haptics.dart';
import '../theme/app_motion.dart';

// Swiping [child] takes the same step as the arrows or tabs: right for [onPrevious], left for [onNext]. Null means there is no such step, and with both null a swipe does nothing. The content follows the finger, and after a step the new content slides in from the other side. Screen readers use the arrows or tabs instead.
class SwipeSteps extends StatefulWidget {
  const SwipeSteps({
    super.key,
    required this.onPrevious,
    required this.onNext,
    required this.child,
  });

  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final Widget child;

  @override
  State<SwipeSteps> createState() => _SwipeStepsState();
}

class _SwipeStepsState extends State<SwipeSteps>
    with SingleTickerProviderStateMixin {
  // How much of the finger's way the content moves: a hint of the step, and barely at all where there is no step.
  static const _follow = 0.4;
  static const _resist = 0.1;

  // A drag this long, or a flick this fast (per second), takes the step.
  static const _minDrag = 64.0;
  static const _minSpeed = 365.0;

  // How far the content is moved sideways.
  late final _offset = AnimationController.unbounded(vsync: this, value: 0);
  var _dragged = 0.0;

  VoidCallback? _stepTo(double direction) =>
      direction > 0 ? widget.onPrevious : widget.onNext;

  void _moveTo(double offset) {
    if (!MediaQuery.disableAnimationsOf(context)) _offset.value = offset;
  }

  void _update(DragUpdateDetails details) {
    _dragged += details.delta.dx;
    _moveTo(_dragged * (_stepTo(_dragged) == null ? _resist : _follow));
  }

  void _end(DragEndDetails details) {
    final speed = details.velocity.pixelsPerSecond.dx;
    final isFlick = speed.abs() >= _minSpeed;
    final step = isFlick || _dragged.abs() >= _minDrag
        ? _stepTo(isFlick ? speed : _dragged)
        : null;
    if (step != null) {
      haptic();
      step();
      _moveTo(-_offset.value);
    }
    _offset.animateTo(0, duration: AppMotion.slide, curve: AppMotion.curve);
  }

  @override
  void dispose() {
    _offset.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final canSwipe = widget.onPrevious != null || widget.onNext != null;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onHorizontalDragStart: canSwipe ? (_) => _dragged = 0 : null,
      onHorizontalDragUpdate: canSwipe ? _update : null,
      onHorizontalDragEnd: canSwipe ? _end : null,
      child: AnimatedBuilder(
        animation: _offset,
        builder: (_, child) =>
            Transform.translate(offset: Offset(_offset.value, 0), child: child),
        child: widget.child,
      ),
    );
  }
}

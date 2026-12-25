import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_motion.dart';

// Progress ring with centered content, sized by the caller between [minSize] and [maxSize]. Progress and color changes animate briefly, or snap when the platform disables animations.
class CircularTimerRing extends StatelessWidget {
  const CircularTimerRing({
    super.key,
    required this.progress,
    required this.color,
    required this.trackColor,
    required this.size,
    required this.child,
  });

  // Ring size in docs/ui-design.md; the type scale is specified at it.
  static const specSize = 260.0;
  static const minSize = 200.0;
  static const maxSize = 320.0;
  static const _strokeWidth = 10.0;

  final double size;
  final double progress;
  final Color color;
  final Color trackColor;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = AppMotion.of(context, AppMotion.slide);

    return SizedBox.square(
      dimension: size,
      child: TweenAnimationBuilder(
        tween: ColorTween(end: trackColor),
        duration: duration,
        curve: AppMotion.curve,
        builder: (context, animatedTrack, _) => TweenAnimationBuilder(
          tween: ColorTween(end: color),
          duration: duration,
          curve: AppMotion.curve,
          builder: (context, animatedColor, _) => TweenAnimationBuilder(
            tween: Tween(end: progress),
            duration: duration,
            curve: AppMotion.curve,
            builder: (context, animatedProgress, _) => CustomPaint(
              painter: _RingPainter(
                trackColor: animatedTrack,
                progress: animatedProgress,
                color: animatedColor,
              ),
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Center(child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  const _RingPainter({
    required this.trackColor,
    required this.progress,
    required this.color,
  });

  // The colours are null only by the type of ColorTween.
  final Color? trackColor;
  final double progress;
  final Color? color;

  @override
  void paint(Canvas canvas, Size size) {
    const stroke = CircularTimerRing._strokeWidth;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    if (trackColor case final trackColor?) {
      canvas.drawOval(rect, paint..color = trackColor);
    }

    final color = this.color;
    if (progress <= 0 || color == null) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      paint
        ..color = color
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.color != color ||
      oldDelegate.trackColor != trackColor;
}

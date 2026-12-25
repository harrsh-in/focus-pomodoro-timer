import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../domain/stats_models.dart';

// Seven vertical bars, oldest first, with a dashed daily target line.
class WeeklyFocusChart extends StatelessWidget {
  const WeeklyFocusChart({
    super.key,
    required this.days,
    required this.targetSec,
  });

  final List<DayTotal> days;
  final int targetSec;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final type = AppTypography.of(context);
    final spoken = days
        .map(
          (day) =>
              '${weekdayShort(day.day)} ${spokenDuration(Duration(seconds: day.focusSec))}',
        )
        .join(', ');

    return Semantics(
      label:
          'Focus time, last 7 days: $spoken. Daily target ${spokenDuration(Duration(seconds: targetSec))}',
      excludeSemantics: true,
      child: Column(
        children: [
          Expanded(
            // Bars and target move to their new height together.
            child: TweenAnimationBuilder(
              tween: _HeightsTween(
                end: [
                  targetSec.toDouble(),
                  for (final day in days) day.focusSec.toDouble(),
                ],
              ),
              duration: AppMotion.of(context, AppMotion.slide),
              curve: AppMotion.curve,
              builder: (context, heights, _) => CustomPaint(
                size: Size.infinite,
                painter: _BarsPainter(
                  colors: colors,
                  values: heights.sublist(1),
                  targetSec: heights.first,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var index = 0; index < days.length; index++)
                Expanded(
                  child: Text(
                    weekdayShort(days[index].day),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    // Weight as well as colour marks today.
                    style: type.captionMono.copyWith(
                      color: index == days.length - 1
                          ? colors.textPrimary
                          : colors.textSecondary,
                      fontWeight: index == days.length - 1
                          ? FontWeight.w600
                          : null,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeightsTween extends Tween<List<double>> {
  _HeightsTween({super.end});

  @override
  List<double> lerp(double t) {
    final to = end ?? const [];
    final from = begin ?? to;
    return [
      for (final (index, height) in to.indexed)
        from[index] + (height - from[index]) * t,
    ];
  }
}

class _BarsPainter extends CustomPainter {
  const _BarsPainter({
    required this.colors,
    required this.values,
    required this.targetSec,
  });

  static const _barWidth = 16.0;
  static const _dotSize = 4.0;

  final AppColors colors;
  final List<double> values;
  final double targetSec;

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = [targetSec, ...values].reduce(math.max);
    if (maxValue <= 0) return;
    // Headroom keeps the tallest bar and the target line off the top edge.
    final scale = size.height / (maxValue * 1.1);
    final slot = size.width / values.length;
    final paint = Paint();

    for (var index = 0; index < values.length; index++) {
      paint.color = index == values.length - 1
          ? colors.accent
          : colors.borderInteractive;
      final centerX = slot * (index + 0.5);
      final value = values[index];
      if (value <= 0) {
        canvas.drawCircle(
          Offset(centerX, size.height - _dotSize / 2),
          _dotSize / 2,
          paint,
        );
        continue;
      }
      final height = (value * scale).clamp(_dotSize, size.height);
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(
            centerX - _barWidth / 2,
            size.height - height,
            _barWidth,
            height,
          ),
          topLeft: const Radius.circular(_barWidth / 2),
          topRight: const Radius.circular(_barWidth / 2),
        ),
        paint,
      );
    }

    if (targetSec <= 0) return;
    final targetY = size.height - targetSec * scale;
    final dash = Paint()
      ..color = colors.textMuted
      ..strokeWidth = 1;
    for (double dashStart = 0; dashStart < size.width; dashStart += 8) {
      canvas.drawLine(
        Offset(dashStart, targetY),
        Offset(dashStart + 4, targetY),
        dash,
      );
    }
  }

  @override
  bool shouldRepaint(_BarsPainter oldDelegate) =>
      oldDelegate.colors != colors ||
      oldDelegate.targetSec != targetSec ||
      !listEquals(oldDelegate.values, values);
}

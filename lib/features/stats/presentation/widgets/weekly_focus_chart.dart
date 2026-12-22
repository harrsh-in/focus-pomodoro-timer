import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/utils/time_formatter.dart';
import '../../data/stats_repository.dart';

/// Seven vertical bars, oldest first, with a dashed daily target line.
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
          (d) =>
              '${weekdayShort(d.day)} '
              '${spokenDuration(Duration(seconds: d.focusSec))}',
        )
        .join(', ');

    return Semantics(
      label:
          'Focus time, last 7 days: $spoken. '
          'Daily target ${spokenDuration(Duration(seconds: targetSec))}',
      excludeSemantics: true,
      child: Column(
        children: [
          Expanded(
            child: CustomPaint(
              size: Size.infinite,
              painter: _BarsPainter(
                colors: colors,
                values: [for (final d in days) d.focusSec],
                targetSec: targetSec,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var i = 0; i < days.length; i++)
                Expanded(
                  child: Text(
                    weekdayShort(days[i].day),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    // Weight as well as colour marks today.
                    style: type.captionMono.copyWith(
                      color: i == days.length - 1
                          ? colors.textPrimary
                          : colors.textSecondary,
                      fontWeight: i == days.length - 1 ? FontWeight.w600 : null,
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

class _BarsPainter extends CustomPainter {
  const _BarsPainter({
    required this.colors,
    required this.values,
    required this.targetSec,
  });

  static const _barWidth = 16.0;
  static const _dotSize = 4.0;

  final AppColors colors;
  final List<int> values;
  final int targetSec;

  @override
  void paint(Canvas canvas, Size size) {
    final maxValue = [targetSec, ...values].reduce((a, b) => a > b ? a : b);
    if (maxValue <= 0) return;
    // Headroom keeps the tallest bar and the target line off the top edge.
    final scale = size.height / (maxValue * 1.1);
    final slot = size.width / values.length;
    final paint = Paint();

    for (var i = 0; i < values.length; i++) {
      paint.color = i == values.length - 1
          ? colors.accentFocus
          : colors.borderInteractive;
      final centerX = slot * (i + 0.5);
      final value = values[i];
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
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        paint,
      );
    }

    if (targetSec <= 0) return;
    final y = size.height - targetSec * scale;
    final dash = Paint()
      ..color = colors.textMuted
      ..strokeWidth = 1;
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawLine(Offset(x, y), Offset(x + 4, y), dash);
    }
  }

  @override
  bool shouldRepaint(_BarsPainter old) =>
      old.colors != colors ||
      old.targetSec != targetSec ||
      !_listEquals(old.values, values);

  static bool _listEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

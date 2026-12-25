import 'dart:ui';

// Cell positions and tap snapping for the grid. Week columns run left to right, weekday rows top to bottom, below a row for month names.
class HeatmapGeometry {
  const HeatmapGeometry({
    required this.weeks,
    required this.today,
    required this.cell,
  });

  static const gap = 3.0;
  // Room for the outline drawn outside a cell.
  static const pad = 2.0;
  static const headerHeight = 16.0;

  final List<DateTime> weeks;
  final DateTime today;
  final double cell;

  double get top => pad + headerHeight;
  double get width => 2 * pad + weeks.length * cell + (weeks.length - 1) * gap;
  double get height => top + 7 * cell + 6 * gap + pad;

  Rect rect(int column, int row) => Rect.fromLTWH(
    pad + column * (cell + gap),
    top + row * (cell + gap),
    cell,
    cell,
  );

  DateTime day(int column, int row) => DateTime(
    weeks[column].year,
    weeks[column].month,
    weeks[column].day + row,
  );

  // The cell whose centre is nearest [position]; never later than today.
  DateTime snap(Offset position) {
    final column = ((position.dx - pad - cell / 2) / (cell + gap))
        .round()
        .clamp(0, weeks.length - 1);
    final row = ((position.dy - top - cell / 2) / (cell + gap)).round().clamp(
      0,
      6,
    );
    final picked = day(column, row);
    return picked.isAfter(today) ? today : picked;
  }
}

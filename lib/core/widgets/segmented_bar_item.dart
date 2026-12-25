import 'package:material_ui/material_ui.dart';

// One choice of a SegmentedBar.
class SegmentedBarItem<T> {
  const SegmentedBarItem({
    required this.value,
    required this.label,
    this.icon,
    this.semanticLabel,
  });

  final T value;
  final String label;
  final IconData? icon;

  // Spoken label when it differs from [label], such as "Dark theme".
  final String? semanticLabel;
}

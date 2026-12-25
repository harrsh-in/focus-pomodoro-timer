import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_typography.dart';

// One number of today with its name below it.
class KpiFigure extends StatelessWidget {
  const KpiFigure({
    super.key,
    required this.label,
    required this.value,
    this.spokenValue,
  });

  final String label;
  final String value;
  final String? spokenValue;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    // Three figures share a narrow row: shrink, never break a word.
    Widget line(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, style: style),
    );
    return Semantics(
      label: '$label: ${spokenValue ?? value}',
      excludeSemantics: true,
      child: Column(
        spacing: 4,
        children: [
          line(
            value,
            type.headingScreen.copyWith(
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
          line(label, type.bodySecondary),
        ],
      ),
    );
  }
}

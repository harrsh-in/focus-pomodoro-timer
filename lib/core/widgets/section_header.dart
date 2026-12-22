import 'package:material_ui/material_ui.dart';

import '../theme/app_typography.dart';

/// Uppercase section title that screen readers list as a heading.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.text, {super.key, this.bottomPadding = 8});

  final String text;
  final double bottomPadding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: bottomPadding),
    // container: its own node, so it is not merged into the card around it.
    child: Semantics(
      header: true,
      container: true,
      child: Text(text, style: AppTypography.of(context).headingSection),
    ),
  );
}

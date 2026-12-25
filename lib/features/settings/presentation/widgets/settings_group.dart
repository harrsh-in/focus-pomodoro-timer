import 'package:material_ui/material_ui.dart';

import '../../../../core/widgets/surface_card.dart';

// Card with hairline dividers between rows.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SurfaceCard(
    padding: EdgeInsets.zero,
    child: Column(
      children: [
        for (var index = 0; index < children.length; index++) ...[
          if (index > 0) const Divider(indent: 16, endIndent: 16),
          children[index],
        ],
      ],
    ),
  );
}

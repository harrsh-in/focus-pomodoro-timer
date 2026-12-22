import 'package:material_ui/material_ui.dart';

/// Small filled circle in a tag's colour.
class TagDot extends StatelessWidget {
  const TagDot({super.key, required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => Container(
    width: 8,
    height: 8,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';

// Card on the surface colour. Its shade alone sets it apart from the screen. It is a Material, so list tiles inside it draw on the card and are clipped to its corners.
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(AppTheme.cardPadding),
  });

  final Widget child;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.of(context).bgSurface,
    borderRadius: AppTheme.corners,
    clipBehavior: Clip.antiAlias,
    child: Padding(padding: padding, child: child),
  );
}

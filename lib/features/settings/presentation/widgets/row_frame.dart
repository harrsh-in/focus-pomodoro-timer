import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';

// The look every settings row shares, with a hairline below. The line is not the shape of the list tile: that one is painted on the page behind, so it lags on a scroll and does not fade with its row.
class RowFrame extends StatelessWidget {
  const RowFrame({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: colors.borderSubtle,
            width: AppTheme.hairlineWidth,
          ),
        ),
      ),
      child: ListTileTheme(
        data: ListTileThemeData(
          contentPadding: EdgeInsets.zero,
          minTileHeight: AppTheme.minRowHeight,
          minLeadingWidth: AppTheme.rowIconSize,
          horizontalTitleGap: AppTheme.rowGap,
          iconColor: colors.textPrimary,
        ),
        child: child,
      ),
    );
  }
}

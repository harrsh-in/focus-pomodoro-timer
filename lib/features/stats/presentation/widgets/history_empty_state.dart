import 'package:material_ui/material_ui.dart';

import '../../../../core/platform/haptics.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_typography.dart';
import '../../../../core/widgets/surface_card.dart';

class HistoryEmptyState extends StatelessWidget {
  const HistoryEmptyState({super.key, required this.onStartFocusing});

  final VoidCallback onStartFocusing;

  @override
  Widget build(BuildContext context) {
    final type = AppTypography.of(context);
    return SurfaceCard(
      child: SizedBox(
        width: double.infinity,
        child: Column(
          children: [
            Text('No focus sessions yet', style: type.bodyPrimary),
            const SizedBox(height: 4),
            Text(
              'Finished sessions will show up here.',
              style: type.bodySecondary,
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: withHaptic(onStartFocusing),
              child: Text(
                'Start focusing',
                style: type.bodyPrimary.copyWith(
                  color: AppColors.of(context).onAccent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

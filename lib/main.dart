import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/database/app_database.dart';
import 'core/theme/app_colors.dart';
import 'features/timer/data/tag_repository.dart';
import 'features/timer/data/timer_snapshot_repository.dart';
import 'features/timer/presentation/timer_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bgCanvas,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  final db = await AppDatabase.open();
  final timerController = TimerController(
    snapshotRepository: TimerSnapshotRepository(db),
    tagRepository: TagRepository(db),
  );
  await timerController.init();

  runApp(PomodoroApp(timerController: timerController));
}

import 'package:material_ui/material_ui.dart';

import 'fade_on_change.dart';
import 'swipe_steps.dart';

// The page of the open tab of the [DefaultTabController] above. All pages stay built, so each keeps its scroll position. A swipe opens the tab next to it.
class TabPages extends StatelessWidget {
  const TabPages(this.pages, {super.key});

  final List<Widget> pages;

  @override
  Widget build(BuildContext context) {
    final controller = DefaultTabController.of(context);
    VoidCallback? step(int by) {
      final index = controller.index + by;
      return index >= 0 && index < pages.length
          ? () => controller.animateTo(index)
          : null;
    }

    return ListenableBuilder(
      listenable: controller,
      builder: (_, _) => SwipeSteps(
        onPrevious: step(-1),
        onNext: step(1),
        child: FadeOnChange(
          value: controller.index,
          child: IndexedStack(index: controller.index, children: pages),
        ),
      ),
    );
  }
}

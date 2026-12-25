import 'package:material_ui/material_ui.dart';

// Motion from docs/ui-design.md §7. It only answers a tap or a change of data; nothing plays on its own.
abstract final class AppMotion {
  // A color or icon that changes in place.
  static const fade = Duration(milliseconds: 150);

  // Anything that moves, grows or is replaced.
  static const slide = Duration(milliseconds: 250);
  static const curve = Curves.easeOutCubic;

  // [duration], or none with reduced motion on the phone.
  static Duration of(BuildContext context, Duration duration) =>
      MediaQuery.disableAnimationsOf(context) ? Duration.zero : duration;
}

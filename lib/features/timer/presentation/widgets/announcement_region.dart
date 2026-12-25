import 'dart:async';

import 'package:material_ui/material_ui.dart';

// Reads out each of [messages] to screen readers. A live region speaks when its label changes, which Android prefers to announcement events.
class AnnouncementRegion extends StatefulWidget {
  const AnnouncementRegion({
    super.key,
    required this.messages,
    required this.child,
  });

  final Stream<String> messages;
  final Widget child;

  @override
  State<AnnouncementRegion> createState() => _AnnouncementRegionState();
}

class _AnnouncementRegionState extends State<AnnouncementRegion> {
  final _message = ValueNotifier('');
  late final StreamSubscription<String> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = widget.messages.listen(
      (message) => _message.value = message,
    );
  }

  @override
  void dispose() {
    _subscription.cancel();
    _message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      // One pixel, so TalkBack does not skip it as empty.
      Positioned(
        top: 0,
        left: 0,
        right: 0,
        height: 1,
        child: ValueListenableBuilder(
          valueListenable: _message,
          builder: (context, message, _) => Semantics(
            liveRegion: true,
            label: message,
            child: const SizedBox.expand(),
          ),
        ),
      ),
    ],
  );
}

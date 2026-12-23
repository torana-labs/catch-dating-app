import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The map's loading state: the bare canvas, shimmering edge to edge. Both the
/// Explore map and the event location map show it under their own controls
/// while they load.
class EventMapLoadingBody extends StatelessWidget {
  const EventMapLoadingBody({super.key});

  @override
  Widget build(BuildContext context) => SizedBox.expand(
    child: CatchSkeleton.box(
      width: double.infinity,
      height: double.infinity,
      borderRadius: BorderRadius.zero,
    ),
  );
}

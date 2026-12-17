import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The map's loading state: a skeleton map with a pin, a label and a control.
/// Both the Explore map and the event location map show it while they load.
class EventMapLoadingBody extends StatelessWidget {
  const EventMapLoadingBody({super.key});

  @override
  Widget build(BuildContext context) {
    final t = CatchTokens.of(context);

    return Stack(
      children: [
        Positioned.fill(
          child: CatchSkeleton.box(
            width: double.infinity,
            height: double.infinity,
            borderRadius: BorderRadius.zero,
          ),
        ),
        Center(
          child: CatchSkeleton.circle(
            size: CatchLayout.eventMapLoadingPinExtent,
          ),
        ),
        Positioned(
          left: CatchSpacing.s5,
          top: CatchSpacing.s5,
          child: CatchSkeleton.box(
            width: CatchLayout.eventMapLoadingLabelWidth,
            height: CatchSpacing.s9,
            radius: CatchRadius.pill,
            borderColor: t.line,
          ),
        ),
        Positioned(
          right: CatchSpacing.s5,
          bottom: CatchSpacing.s5,
          child: CatchSkeleton.circle(),
        ),
      ],
    );
  }
}

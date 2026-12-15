import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// An unlocked assignment: its badge above the rows in one tile.
class EventSuccessAssignmentSurface extends StatelessWidget {
  const EventSuccessAssignmentSurface({
    super.key,
    required this.title,
    required this.child,
  });

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CatchSurface(
      padding: CatchSurfacePadding.md,
      child: CatchStack(
        align: CatchStackAlign.start,
        children: [
          CatchBadge(
            label: title,
            tone: CatchBadgeTone.success,
            icon: CatchIcons.magic,
          ),
          child,
        ],
      ),
    );
  }
}

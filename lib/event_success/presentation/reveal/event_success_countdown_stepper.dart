import 'package:catch_dating_app/event_success/presentation/event_success_progress_status.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The reveal's beats in order, one equal-width badge each: done beats take
/// the success tick, the current beat is solid and the ones to come wait in
/// outline.
class EventSuccessCountdownStepper extends StatelessWidget {
  const EventSuccessCountdownStepper({
    super.key,
    required this.items,
    required this.currentIndex,
  }) : assert(items.length > 0),
       assert(currentIndex >= 0),
       assert(currentIndex < items.length);

  final List<({String label, IconData icon})> items;
  final int currentIndex;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      equal: true,
      children: [
        for (final (index, item) in items.indexed)
          switch (EventSuccessProgressStatus.fromPosition(
            index: index,
            currentIndex: currentIndex,
          )) {
            EventSuccessProgressStatus.complete => CatchBadge(
              label: item.label,
              tone: CatchBadgeTone.success,
              icon: CatchIcons.success,
            ),
            EventSuccessProgressStatus.current => CatchBadge(
              label: item.label,
              tone: CatchBadgeTone.gold,
              emphasis: CatchBadgeEmphasis.solid,
              icon: item.icon,
            ),
            EventSuccessProgressStatus.future => CatchBadge(
              label: item.label,
              emphasis: CatchBadgeEmphasis.outline,
              icon: item.icon,
            ),
          },
      ],
    );
  }
}

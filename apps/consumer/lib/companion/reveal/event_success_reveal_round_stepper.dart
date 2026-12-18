import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One badge per round: revealed rounds in success, the round about to
/// reveal in warning, the rest neutral.
class EventSuccessRevealRoundStepper extends StatelessWidget {
  const EventSuccessRevealRoundStepper({
    super.key,
    required this.roundCount,
    required this.activeRoundIndex,
    required this.revealedThrough,
  });

  final int roundCount;
  final int activeRoundIndex;
  final int revealedThrough;

  @override
  Widget build(BuildContext context) {
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      wrap: true,
      children: [
        for (var index = 0; index < roundCount; index++)
          CatchBadge(
            label: context.l10n
                .eventSuccessEventSuccessLiveRevealWidgetsLabelRValue1(
                  value1: index + 1,
                ),
            tone: index <= revealedThrough
                ? CatchBadgeTone.success
                : index == activeRoundIndex
                ? CatchBadgeTone.warning
                : CatchBadgeTone.neutral,
          ),
      ],
    );
  }
}

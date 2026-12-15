import 'package:catch_dating_app/contexts/live/domain/event_success_plan.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_countdown_indicator.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_countdown_notice_row_list.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_countdown_stepper.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_dating_app/event_success/presentation/reveal/event_success_reveal_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class EventSuccessCountdownSurface extends StatelessWidget {
  const EventSuccessCountdownSurface({
    super.key,
    required this.plan,
    required this.now,
    required this.kind,
    required this.clue,
  });

  final EventSuccessPlan plan;
  final DateTime now;
  final EventSuccessRevealAssignmentKind kind;
  final String clue;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final seconds = eventSuccessRevealRemainingSeconds(plan, now);
    final progress = plan.revealProgress(now);
    // Reveal pacing is Event Success policy. The reusable rail receives only
    // ordered display items and the resulting sequence position.
    final currentBeatIndex = progress >= 0.78
        ? 2
        : progress >= 0.42
        ? 1
        : 0;
    final beatItems = [
      (
        label: l10n.eventSuccessEventSuccessLiveRevealWidgetsLabelHold,
        icon: CatchIcons.tap,
      ),
      (
        label: l10n.eventSuccessEventSuccessLiveRevealWidgetsLabelWatch,
        icon: CatchIcons.show,
      ),
      (
        label: l10n.eventSuccessEventSuccessLiveRevealWidgetsLabelMove,
        icon: CatchIcons.instant,
      ),
    ];
    final urgency = seconds <= 3
        ? 1.0
        : seconds <= 7
        ? 0.72
        : 0.38;
    return CatchSurface(
      block: CatchSurfaceBlock.spotlight,
      color: CatchSurfaceColor.ink,
      child: CatchStack(
        gap: CatchStackGap.g16,
        align: CatchStackAlign.stretch,
        children: [
          CatchStack(
            direction: CatchStackDirection.row,
            gap: CatchStackGap.g8,
            wrap: true,
            justify: CatchStackJustify.center,
            children: [
              CatchBadge(
                label:
                    l10n.eventSuccessEventSuccessLiveRevealWidgetsLabelRoomHold,
                icon: CatchIcons.lockedUntil,
              ),
              CatchBadge(label: kind.label(l10n), icon: kind.icon),
            ],
          ),
          EventSuccessCountdownIndicator(
            seconds: seconds,
            progress: progress,
            intensity: urgency,
          ),
          CatchStack(
            gap: CatchStackGap.g8,
            children: [
              CatchText(
                _countdownStageHeadline(seconds),
                variant: CatchTextVariant.displaySm,
                align: TextAlign.center,
              ),
              CatchText(
                l10n.eventSuccessEventSuccessLiveRevealWidgetsTextEveryoneGetsThisAssignmentnoun(
                  assignmentNoun: kind.assignmentNoun,
                ),
                align: TextAlign.center,
              ),
            ],
          ),
          EventSuccessCountdownStepper(
            items: beatItems,
            currentIndex: currentBeatIndex,
          ),
          EventSuccessCountdownNoticeRowList(clue: clue),
        ],
      ),
    );
  }
}

String _countdownStageHeadline(int seconds) {
  if (seconds <= 3) return 'Get ready to move.';
  if (seconds <= 7) return 'The room is leaning in.';
  return 'The room is holding together.';
}

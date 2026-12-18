part of '../event_success_companion_screen.dart';

/// Who has arrived, on arrival-class moments. Reads `Event.checkedInCount`
/// (denormalized and kept by Cloud Functions, so it updates through the
/// event listener with no separate reads) and gives a short heartbeat when
/// the count climbs.
class CompanionArrivalProgressIndicator extends StatefulWidget {
  const CompanionArrivalProgressIndicator._({required this.checkedInCount});

  final int checkedInCount;

  @override
  State<CompanionArrivalProgressIndicator> createState() =>
      _CompanionArrivalProgressIndicatorState();
}

/// The arrival count over its caption: a count only, never who.
class CompanionArrivalSection extends StatelessWidget {
  const CompanionArrivalSection._({required this.checkedInCount});

  final int checkedInCount;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final hasArrivals = checkedInCount > 0;
    final caption = hasArrivals
        ? (checkedInCount == 1
              ? l10n.eventSuccessEventSuccessCompanionSharedVisiblecopyPersonHereSoFar
              : l10n.eventSuccessEventSuccessCompanionSharedVisiblecopyPeopleHereSoFar)
        : l10n.eventSuccessEventSuccessCompanionSharedVisiblecopyWaitingForTheRoom;
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g8,
      align: CatchStackAlign.baseline,
      children: [
        CatchText(
          l10n.eventSuccessEventSuccessCompanionSharedTextCheckedincount(
            checkedInCount: checkedInCount,
          ),
          variant: CatchTextVariant.displaySm,
          numeric: true,
        ),
        Expanded(
          child: CatchText(caption, variant: CatchTextVariant.labelKicker),
        ),
      ],
    );
  }
}

/// Compact co-presence: tells the guest they are not here alone, with a
/// short heartbeat the moment the count climbs. Used on solo-feeling
/// surfaces such as the questionnaire.
class CompanionOthersInRoomText extends StatefulWidget {
  const CompanionOthersInRoomText({super.key, required this.checkedInCount});

  final int checkedInCount;

  @override
  State<CompanionOthersInRoomText> createState() =>
      _CompanionOthersInRoomTextState();
}

/// Nothing for the guest to do: the host is running the room.
class CompanionActionsEmptyState extends StatelessWidget {
  const CompanionActionsEmptyState({super.key});

  @override
  Widget build(BuildContext context) {
    return CompanionStageSurface(
      child: CatchStack(
        gap: CatchStackGap.g6,
        children: [
          CatchText(
            context
                .l10n
                .eventSuccessEventSuccessCompanionSharedTextTheHostIsRunning,
            variant: CatchTextVariant.displaySm,
          ),
          CatchText(
            context
                .l10n
                .eventSuccessEventSuccessCompanionSharedTextYourNextPromptOr,
            tone: CatchTextTone.secondary,
          ),
        ],
      ),
    );
  }
}

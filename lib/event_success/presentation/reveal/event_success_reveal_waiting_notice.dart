import 'package:catch_dating_app/event_success/presentation/reveal/event_success_reveal_assignment_kind.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The room is holding the reveal: the host controls when it opens.
class EventSuccessRevealWaitingNotice extends StatelessWidget {
  const EventSuccessRevealWaitingNotice({super.key, required this.kind});

  final EventSuccessRevealAssignmentKind kind;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchNotice.inline(
      tone: CatchNoticeTone.event,
      icon: CatchIcons.lockedUntil,
      title: l10n.eventSuccessEventSuccessLiveRevealWidgetsTextTheRoomIsHolding,
      body: l10n
          .eventSuccessEventSuccessLiveRevealWidgetsTextTheHostControlsThe(
            assignmentNoun: kind.assignmentNoun,
          ),
    );
  }
}

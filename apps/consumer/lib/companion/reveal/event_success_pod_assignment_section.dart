import 'package:catch_consumer_app/companion/reveal/event_success_assignment_surface.dart';
import 'package:catch_dating_app/contexts/live/domain/event_success_assignment.dart';
import 'package:catch_dating_app/contexts/profiles/domain/public_profile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

class EventSuccessPodAssignmentSection extends StatelessWidget {
  const EventSuccessPodAssignmentSection({
    super.key,
    required this.assignment,
    required this.peerProfiles,
    required this.peersLoading,
  });

  final EventSuccessAssignment assignment;
  final List<PublicProfile> peerProfiles;
  final bool peersLoading;

  @override
  Widget build(BuildContext context) {
    return EventSuccessAssignmentSurface(
      title: context
          .l10n
          .eventSuccessEventSuccessLiveRevealWidgetsTitleUnlockedTogether,
      child: CatchStack(
        direction: CatchStackDirection.row,
        gap: CatchStackGap.g8,
        wrap: true,
        children: [
          CatchBadge(
            label: context.l10n
                .eventSuccessEventSuccessLiveRevealWidgetsLabelValue1People(
                  value1: assignment.peerUids.length + 1,
                ),
            icon: CatchIcons.people,
          ),
          if (peersLoading)
            CatchBadge(
              label: context
                  .l10n
                  .eventSuccessEventSuccessLiveRevealWidgetsLabelLoadingPodmates,
              icon: CatchIcons.pending,
            )
          else
            for (final profile in peerProfiles)
              CatchBadge(label: profile.name, icon: CatchIcons.person),
        ],
      ),
    );
  }
}

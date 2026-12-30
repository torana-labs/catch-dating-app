import 'package:catch_host_app/organizer/team/access_state.dart';
import 'package:catch_host_app/organizer/team_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/parts/organizer_team_member_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// The people on the team. The owner sees what each host can do and opens
/// one to change it; everyone else sees who is on it and who to ask.
class OrganizerTeamBody extends StatelessWidget {
  const OrganizerTeamBody({
    super.key,
    required this.state,
    required this.onHost,
    required this.onInvite,
    required this.onRetryAccess,
  });

  final OrganizerTeamState state;

  /// The owner tapped someone else on the team.
  final ValueChanged<OrganizerHostProfile> onHost;

  final VoidCallback onInvite;
  final VoidCallback onRetryAccess;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final access = state.access;
    if (state.alone && state.isOwner) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.firstUse(
            title: l10n.emptyTeamTitle,
            message: l10n.emptyTeamBody,
            action: CatchEmptyAction(
              key: const ValueKey<String>('team-invite'),
              label: l10n.hostProgramTeamInvite,
              onPressed: onInvite,
            ),
          ),
          icon: CatchIcons.people,
        ),
      );
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        if (state.accessFailed)
          CatchSection.failed(
            key: const ValueKey<String>('team-access-failed'),
            message: l10n.loadFailedTeamAccess,
            retryLabel: l10n.sharedActionTryAgain,
            onRetry: onRetryAccess,
          ),
        if (CatchFilled.of(state.hosts) case final hosts?)
          CatchSection(
            children: [
              for (final host in hosts)
                OrganizerTeamMemberRow(
                  key: ValueKey<String>('team-host-${host.uid}'),
                  host: host,
                  isOwner: state.organizer.isOwnedBy(host.uid),
                  detail: host.uid == state.currentUid
                      ? l10n.hostOrganizerTeamYou
                      : access == null || state.organizer.isOwnedBy(host.uid)
                      ? null
                      : organizerAccessSummary(l10n, access.hostCan(host.uid)),
                  onTap: state.isOwner && !state.organizer.isOwnedBy(host.uid)
                      ? () => onHost(host)
                      : null,
                ),
            ],
          ),
        CatchText(
          !state.isOwner
              ? l10n.hostOrganizerTeamHostNote(
                  owner: organizerOwnerName(state.organizer),
                )
              : l10n.hostOrganizerTeamOwnerNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}

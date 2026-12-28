import 'package:catch_host_app/organizer/team/access_copy.dart';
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
  });

  final OrganizerTeamState state;

  /// The owner tapped someone else on the team.
  final ValueChanged<OrganizerHostProfile> onHost;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final alone = state.hosts.every((host) => host.uid == state.currentUid);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchSection(
          empty: l10n.hostOrganizerTeamEmpty,
          children: [
            for (final host in state.hosts)
              _TeamRow(
                key: ValueKey<String>('team-host-${host.uid}'),
                state: state,
                host: host,
                onHost: onHost,
              ),
          ],
        ),
        CatchText(
          !state.isOwner
              ? l10n.hostOrganizerTeamHostNote(
                  owner: organizerOwnerName(state.organizer),
                )
              : alone
              ? l10n.hostOrganizerTeamAloneNote
              : l10n.hostOrganizerTeamOwnerNote,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
      ],
    );
  }
}

class _TeamRow extends StatelessWidget {
  const _TeamRow({
    super.key,
    required this.state,
    required this.host,
    required this.onHost,
  });

  final OrganizerTeamState state;
  final OrganizerHostProfile host;
  final ValueChanged<OrganizerHostProfile> onHost;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isYou = host.uid == state.currentUid;
    final isOwner = state.organizer.isOwnedBy(host.uid);
    final access = state.access;
    return OrganizerTeamMemberRow(
      host: host,
      isOwner: isOwner,
      detail: isYou
          ? l10n.hostOrganizerTeamYou
          : isOwner || access == null
          ? null
          : organizerAccessSummary(l10n, access.hostCan(host.uid)),
      onTap: state.isOwner && !isOwner ? () => onHost(host) : null,
    );
  }
}

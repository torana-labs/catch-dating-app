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
    this.loading = false,
  });

  final OrganizerTeamState state;

  /// What each host can do is still being read.
  final bool loading;

  /// The owner tapped someone else on the team.
  final ValueChanged<OrganizerHostProfile> onHost;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final access = state.access;
    final alone = state.hosts.every((host) => host.uid == state.currentUid);
    return CatchDataBody<OrganizerTeamState>(
      data: loading ? const CatchData.loading() : CatchData.ready(state),
      sample: state,
      sectionsBuilder: (state) => [
        CatchSection(
          empty: l10n.hostOrganizerTeamEmpty,
          footer: CatchText(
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
          children: [
            for (final host in state.hosts)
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
      ],
    );
  }
}

import 'package:catch_host_app/programs/staff/widgets/staff_invites_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// "How will you host?": start an organizer of your own, or join the team
/// of one that already runs.
///
/// Program invites waiting for this number come first, each with Join.
/// Joining an organizer needs it to add this number, so "Join a team" opens a
/// panel with the number and a share button instead of a request.
class HostStartBody extends StatelessWidget {
  const HostStartBody({
    super.key,
    required this.phoneNumber,
    required this.joinOpen,
    this.invites = const [],
    this.onJoinInvite,
    this.onRetryInvites,
    required this.onStartOwn,
    required this.onJoin,
    required this.onShareNumber,
  });

  /// The signed-in number, as the organizer should type it; null when the
  /// account has none to show.
  final String? phoneNumber;

  /// Whether the join panel is open.
  final bool joinOpen;

  /// The staff invites waiting for this number.
  final List<ProgramStaffInvite> invites;
  final ValueChanged<ProgramStaffInvite>? onJoinInvite;

  /// Set when the invites could not be read.
  final VoidCallback? onRetryInvites;

  final VoidCallback onStartOwn;
  final VoidCallback onJoin;
  final VoidCallback onShareNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final number = phoneNumber;
    return CatchPageBody.screen(
      children: [
        if (invites.isNotEmpty)
          StaffInvitesSection(
            invites: invites,
            onJoin: (invite) => onJoinInvite?.call(invite),
          ),
        if (onRetryInvites case final retry?)
          CatchNotice.inline(
            key: const ValueKey<String>('host-start-invites-failed'),
            tone: CatchNoticeTone.neutral,
            icon: CatchIcons.info,
            body: l10n.hostStaffInvitesFailed,
            action: CatchNoticeAction(
              label: l10n.hostStaffTryAgain,
              onPressed: retry,
            ),
          ),
        CatchText(l10n.hostStartLead, tone: CatchTextTone.secondary),
        CatchSection(
          children: [
            CatchIndexRow(
              key: const ValueKey<String>('host-start-own'),
              icon: CatchIcons.add,
              title: l10n.hostStartOwnTitle,
              subtitle: l10n.hostStartOwnNote,
              density: CatchIndexRowSize.regular,
              end: const CatchRowEnd.opens(),
              onTap: onStartOwn,
            ),
            CatchIndexRow(
              key: const ValueKey<String>('host-start-join'),
              icon: CatchIcons.people,
              title: l10n.hostStartJoinTitle,
              subtitle: l10n.hostStartJoinNote,
              density: CatchIndexRowSize.regular,
              selected: joinOpen,
              end: !joinOpen
                  ? const CatchRowEnd.opens()
                  : const CatchRowEnd.none(),
              onTap: joinOpen ? null : onJoin,
            ),
          ],
        ),
        if (joinOpen)
          CatchStack(
            key: const ValueKey<String>('host-start-join-panel'),
            align: CatchStackAlign.start,
            gap: CatchStackGap.g16,
            children: [
              CatchStack(
                align: CatchStackAlign.start,
                gap: CatchStackGap.g4,
                children: [
                  CatchText(
                    l10n.hostStartJoinAsk,
                    variant: CatchTextVariant.labelAction,
                  ),
                  if (number != null)
                    CatchText(
                      number,
                      key: const ValueKey<String>('host-start-number'),
                      variant: CatchTextVariant.displaySm,
                    ),
                ],
              ),
              CatchText(
                l10n.hostStartJoinWaiting,
                tone: CatchTextTone.secondary,
              ),
              if (number != null)
                CatchButton(
                  key: const ValueKey<String>('host-start-share-number'),
                  label: l10n.hostStartJoinShare,
                  leading: CatchIcon(CatchIcons.share),
                  onPressed: onShareNumber,
                ),
            ],
          ),
      ],
    );
  }
}

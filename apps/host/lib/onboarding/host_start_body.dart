import 'package:catch_host_app/programs/staff/widgets/staff_invites_section.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/programmes.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// "How will you host?": start an organizer of your own, or join the team
/// of one that already runs.
///
/// Program invites waiting for this number come first, each with Join.
/// Joining an organizer needs it to add this number, so "Join a team" shows the
/// number with a share button instead of sending a request.
class HostStartBody extends StatelessWidget {
  const HostStartBody({
    super.key,
    required this.phoneNumber,
    this.invites = const [],
    this.onJoinInvite,
    this.onRetryInvites,
    required this.onStartOwn,
    required this.onShareNumber,
  });

  /// The signed-in number, as the organizer should type it; null when the
  /// account has none to show.
  final String? phoneNumber;

  /// The staff invites waiting for this number.
  final List<ProgramStaffInvite> invites;
  final ValueChanged<ProgramStaffInvite>? onJoinInvite;

  /// Set when the invites could not be read.
  final VoidCallback? onRetryInvites;

  final VoidCallback onStartOwn;
  final VoidCallback onShareNumber;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final number = phoneNumber;
    return CatchPageBody.sections([
      if (invites.isNotEmpty)
        StaffInvitesSection(
          invites: invites,
          onJoin: (invite) => onJoinInvite?.call(invite),
        ),
      if (onRetryInvites case final retry?)
        CatchNotice.inline(
          key: const ValueKey<String>('host-start-invites-failed'),
          tone: CatchNoticeTone.danger,
          body: l10n.hostStaffInvitesFailed,
          actions: [
            CatchNoticeAction.reload(
              label: l10n.hostStaffTryAgain,
              onPressed: retry,
            ),
          ],
        ),
      CatchSection(
        children: [
          CatchLinkRow(
            key: const ValueKey<String>('host-start-own'),
            title: l10n.hostStartOwnTitle,
            support: l10n.hostStartOwnNote,
            onTap: onStartOwn,
          ),
        ],
      ),
      CatchSection(
        key: const ValueKey<String>('host-start-join'),
        title: l10n.hostStartJoinTitle,
        footer: CatchText(
          l10n.hostStartJoinWaiting,
          variant: CatchTextVariant.bodySmall,
          tone: CatchTextTone.secondary,
        ),
        children: [
          if (number == null)
            CatchText(l10n.hostStartJoinNote)
          else
            CatchFactRow(
              key: const ValueKey<String>('host-start-number'),
              label: l10n.hostStartJoinAsk,
              value: number,
              action: CatchRowEndAction(
                key: const ValueKey<String>('host-start-share-number'),
                label: l10n.eventPageShare,
                semanticLabel: l10n.hostStartJoinShare,
                onPressed: onShareNumber,
              ),
            ),
        ],
      ),
    ], lane: CatchPageBodySize.reading);
  }
}

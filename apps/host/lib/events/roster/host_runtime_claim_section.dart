import 'dart:async';

import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_events/domain/event_runtime_claim_request.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Web guests asking to come in as a name on the list. Approve is on the row
/// when there is only one name they can be; the row opens everything else.
class HostRuntimeClaimSection extends StatelessWidget {
  const HostRuntimeClaimSection({
    super.key,
    required this.claims,
    required this.attendees,
    required this.pendingUid,
    required this.onApprove,
    required this.onReject,
  });

  final List<EventRuntimeClaimRequest> claims;
  final List<EventAttendee> attendees;

  /// The guest whose answer is on its way; another waits for it.
  final String? pendingUid;
  final void Function(EventRuntimeClaimRequest claim, String attendeeId)
  onApprove;
  final ValueChanged<EventRuntimeClaimRequest> onReject;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostsOperationalRosterClaimsPending(count: claims.length),
      children: [
        for (final claim in claims)
          CatchPersonRow(
            key: ValueKey('runtime-claim-${claim.uid}'),
            name: claim.displayName,
            support: l10n.hostsOperationalRosterClaimPhone(
              phoneLastFour: claim.phoneLastFour,
            ),
            action: CatchRowEndAction(
              label: claim.candidateAttendeeIds.length == 1
                  ? l10n.hostsOperationalRosterClaimApprove
                  : l10n.hostsOperationalRosterClaimAnswer,
              busy: pendingUid == claim.uid,
              onPressed: () {
                if (pendingUid != null) return;
                if (claim.candidateAttendeeIds case [final only]) {
                  onApprove(claim, only);
                } else {
                  unawaited(_open(context, claim));
                }
              },
            ),
            onTap: () {
              if (pendingUid == null) unawaited(_open(context, claim));
            },
          ),
      ],
    );
  }

  Future<void> _open(
    BuildContext context,
    EventRuntimeClaimRequest claim,
  ) async {
    final answer = await showCatchBottomSheet<HostRuntimeClaimAnswer>(
      context: context,
      builder: (_) => HostRuntimeClaimSheet(
        claim: claim,
        attendeesById: {
          for (final attendee in attendees) attendee.id: attendee,
        },
      ),
    );
    if (answer == null) return;
    if (answer.attendeeId case final attendeeId?) {
      onApprove(claim, attendeeId);
    } else {
      onReject(claim);
    }
  }
}

/// The name a waiting guest comes in as; null turns them down.
typedef HostRuntimeClaimAnswer = ({String? attendeeId});

/// One waiting guest: who on the list they are, then Approve or Reject.
class HostRuntimeClaimSheet extends StatefulWidget {
  const HostRuntimeClaimSheet({
    super.key,
    required this.claim,
    required this.attendeesById,
  });

  final EventRuntimeClaimRequest claim;
  final Map<String, EventAttendee> attendeesById;

  @override
  State<HostRuntimeClaimSheet> createState() => _HostRuntimeClaimSheetState();
}

class _HostRuntimeClaimSheetState extends State<HostRuntimeClaimSheet> {
  late String? _picked = switch (widget.claim.candidateAttendeeIds) {
    [final only] => only,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final claim = widget.claim;
    final candidates = claim.candidateAttendeeIds;
    final picked = _picked;
    void answer(String? attendeeId) => Navigator.of(
      context,
    ).pop<HostRuntimeClaimAnswer>((attendeeId: attendeeId));
    return CatchSheet.sections(
      [
        CatchSection(
          title: l10n.hostsOperationalRosterClaimChooseGuest,
          empty: l10n.hostsOperationalRosterClaimNoMatch,
          children: [
            for (final id in candidates)
              CatchChoiceRow(
                key: ValueKey('runtime-claim-guest-$id'),
                title: widget.attendeesById[id]?.displayName ?? id,
                support: widget.attendeesById[id]?.phoneE164,
                selected: id == picked,
                contractExemption:
                    'Who a waiting guest is, sent with the answer.',
                onTap: () => setState(() => _picked = id),
              ),
          ],
        ),
      ],
      title: claim.displayName,
      subtitle: l10n.hostsOperationalRosterClaimPhone(
        phoneLastFour: claim.phoneLastFour,
      ),
      primary: candidates.isEmpty
          ? null
          : CatchDockAction(
              key: const ValueKey('runtime-claim-approve'),
              label: l10n.hostsOperationalRosterClaimApprove,
              onPressed: picked == null ? null : () => answer(picked),
            ),
      secondary: CatchDockAction(
        key: const ValueKey('runtime-claim-reject'),
        label: l10n.hostsOperationalRosterClaimReject,
        destructive: true,
        onPressed: () => answer(null),
      ),
    );
  }
}

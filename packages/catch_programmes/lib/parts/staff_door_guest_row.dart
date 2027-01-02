import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/domain/program_operations.dart';
import 'package:catch_programmes/parts/staff_arrival_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// One household or guest at a function's door: who they are, how many are
/// expected and, as the button, Check in N. Tapping the row opens everything
/// else the door can do for them, undoing a check-in included, so a second tap
/// on Check in never takes it back.
class StaffDoorGuestRow extends StatelessWidget {
  const StaffDoorGuestRow({
    super.key,
    required this.guest,
    required this.onTap,
    required this.onCheckIn,
    this.queued,
    this.doorOpen = true,
    this.busy = false,
  });

  final ProgramDoorGuest guest;

  /// The latest door change this phone holds for the guest, if any.
  final ProgramOperationOutboxStatus? queued;

  /// The function takes check-ins; a closed door shows no buttons.
  final bool doorOpen;

  /// The last tap is still being saved.
  final bool busy;
  final VoidCallback onTap;
  final VoidCallback onCheckIn;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final party = guest.partySize ?? 1;
    return CatchPersonRow(
      name: guest.displayName,
      support: [
        ?guest.householdLabel,
        if (!guest.isCheckedIn)
          switch (guest.rsvpStatus) {
            _ when !guest.invited => l10n.hostStaffDoorPartyExpected(
              count: party,
            ),
            ProgramRsvpStatus.attending => l10n.hostStaffDoorPartyExpected(
              count: party,
            ),
            ProgramRsvpStatus.maybe => l10n.hostProgramCellMaybe,
            ProgramRsvpStatus.declined => l10n.hostProgramKeyNone,
            ProgramRsvpStatus.pending => l10n.hostProgramKeyNoReply,
          },
        if (guest.attendanceStatus == ProgramFunctionAttendanceStatus.noShow)
          l10n.hostStaffDoorNoShow,
        ?guest.responseNote,
      ].join(' · '),
      badge:
          staffQueuedBadge(l10n, queued) ??
          (guest.invited
              ? null
              : CatchIndexRowBadge(label: l10n.hostStaffDoorWalkIn)),
      onTap: doorOpen ? onTap : null,
      value: guest.isCheckedIn ? l10n.hostStaffDoorPartyIn(count: party) : null,
      action: !doorOpen || guest.isCheckedIn
          ? null
          : CatchRowEndAction(
              label: party > 1
                  ? l10n.hostStaffDoorCheckInCount(count: party)
                  : l10n.hostStaffDoorCheckIn,
              busy: busy,
              onPressed: queued == ProgramOperationOutboxStatus.needsReview
                  ? null
                  : onCheckIn,
            ),
    );
  }
}

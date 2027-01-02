import 'package:catch_host_app/programs/staff/staff_door_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_arrival_row.dart';
import 'package:catch_programmes/parts/staff_door_guest_row.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A function's door: how many are in, the meter and the line under it, a
/// closed-door notice, the search, Expected, In and Walk-ins with their
/// counts, and the guests. A row's button checks the whole party in; the row
/// opens everything else.
///
/// Nobody leaves the list by being let in, here or at another door. The list
/// is put in order when the person asks for it: a filter, a search, or Update
/// list.
class StaffDoorBody extends StatelessWidget {
  const StaffDoorBody({
    super.key,
    required this.state,
    required this.onFilter,
    required this.onSearch,
    required this.onSelect,
    required this.onCheckIn,
    required this.onUpdate,
    required this.onRetry,
    this.saving = const {},
  });

  final StaffDoorState state;
  final ValueChanged<StaffDoorFilter> onFilter;
  final ValueChanged<String> onSearch;
  final ValueChanged<ProgramDoorGuest> onSelect;

  /// Checks a guest in with everyone who was expected.
  final ValueChanged<ProgramDoorGuest> onCheckIn;

  /// Puts every guest where they belong now.
  final VoidCallback onUpdate;
  final VoidCallback onRetry;

  /// The guests whose last tap is still being saved.
  final Set<String> saving;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<StaffDoorState>(
      data: switch (state.status) {
        StaffDoorStatus.loading => const CatchData.loading(),
        StaffDoorStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffDoorErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
        StaffDoorStatus.content when state.nobody => CatchData.empty(
          CatchEmptyState(
            icon: CatchIcons.people,
            title: l10n.hostStaffDoorNobody,
            message: state.doorOpen ? l10n.doorNobodyBookedBody : null,
          ),
        ),
        StaffDoorStatus.content => CatchData.ready(state),
      },
      // A closed door says so, whoever is on the list.
      header: state.status != StaffDoorStatus.content || state.doorOpen
          ? null
          : CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              icon: CatchIcons.locked,
              body:
                  state.view!.function.status == ProgramFunctionStatus.cancelled
                  ? l10n.hostStaffDoorCancelled
                  : l10n.hostStaffDoorClosed,
            ),
      sample: StaffDoorState.sample,
      sectionsBuilder: (state) {
        final function = state.view!.function;
        String nameOf(StaffDoorFilter filter) => switch (filter) {
          StaffDoorFilter.expected => l10n.hostStaffDoorExpected,
          StaffDoorFilter.checkedIn => l10n.hostStaffDoorIn,
          StaffDoorFilter.walkIns => l10n.hostStaffDoorWalkInsTab,
        };
        return [
          CatchStack(
            children: [
              CatchSearchField(
                key: const ValueKey<String>('staff-door-search'),
                value: state.query,
                placeholder: l10n.hostStaffDoorSearch,
                semanticLabel: l10n.hostStaffDoorSearchLabel,
                onChanged: onSearch,
              ),
              CatchMetricPicker<StaffDoorFilter>(
                selected: state.filter,
                onChanged: onFilter,
                label: l10n.hostStaffDoorShow,
                options: [
                  for (final filter in StaffDoorFilter.values)
                    CatchOption(
                      value: filter,
                      label: nameOf(filter),
                      count: state.headsUnder(filter),
                    ),
                ],
              ),
            ],
          ),
          CatchSection(
            title: nameOf(state.filter),
            action: CatchSectionAction(
              label: l10n.hostStaffListUpdate,
              onPressed: state.moved ? onUpdate : null,
            ),
            empty: state.query.trim().isNotEmpty
                ? l10n.hostStaffDoorNoMatch
                : switch (state.filter) {
                    StaffDoorFilter.expected =>
                      state.guests.any((guest) => guest.invited)
                          ? l10n.hostStaffDoorAllIn
                          : l10n.doorEmptyNoGuests,
                    StaffDoorFilter.checkedIn => l10n.doorEmpty,
                    StaffDoorFilter.walkIns => l10n.doorEmptyWalkIns,
                  },
            footer:
                function.invitationMode ==
                    ProgramFunctionInvitationMode.selectedGuests
                ? CatchText(
                    l10n.hostStaffDoorOnlyInvitees(function: function.name),
                    variant: CatchTextVariant.bodySmall,
                    tone: CatchTextTone.secondary,
                  )
                : null,
            children: [
              for (final guest in state.shown)
                StaffDoorGuestRow(
                  key: ValueKey<String>('staff-door-guest-${guest.guestId}'),
                  guest: guest,
                  queued: state.queuedFor(guest),
                  doorOpen: state.doorOpen,
                  busy: saving.contains(guest.guestId),
                  onTap: () => onSelect(guest),
                  onCheckIn: () => onCheckIn(guest),
                ),
              if (state.filter == StaffDoorFilter.walkIns)
                for (final walkIn in state.pendingWalkIns)
                  CatchPersonRow(
                    key: ValueKey<String>(
                      'staff-door-walk-in-${walkIn.operationId}',
                    ),
                    name: walkIn.name,
                    badge: staffQueuedBadge(l10n, walkIn.status),
                  ),
            ],
          ),
        ];
      },
    );
  }
}

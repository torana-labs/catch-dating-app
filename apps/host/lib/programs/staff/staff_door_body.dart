import 'package:catch_host_app/programs/staff/staff_door_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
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
        StaffDoorStatus.content => CatchData.ready(state),
      },
      sample: StaffDoorState.sample,
      sectionsBuilder: (state) {
        final counts = state.view!.counts;
        final function = state.view!.function;
        final toCome = counts.expectedHeads - state.headsIn;
        return [
          CatchStack(
            children: [
              CatchText(
                l10n.hostStaffFunctionCounts(
                  checkedIn: state.headsIn,
                  expected: counts.expectedHeads,
                ),
                variant: CatchTextVariant.displayTitle,
                numeric: true,
              ),
              CatchMeter(
                value: state.headsIn,
                max: counts.expectedHeads == 0 ? 1 : counts.expectedHeads,
                label: l10n.hostStaffDoorMeter,
              ),
              CatchText(
                [
                  l10n.hostStaffDoorToCome(count: toCome < 0 ? 0 : toCome),
                  l10n.hostStaffDoorWalkIns(count: counts.walkInCount),
                  if (function.invitationMode ==
                      ProgramFunctionInvitationMode.selectedGuests)
                    l10n.hostStaffDoorOnlyInvitees(function: function.name),
                ].join(' · '),
                variant: CatchTextVariant.bodySmall,
                tone: CatchTextTone.secondary,
              ),
            ],
          ),
          if (!state.doorOpen)
            CatchNotice.inline(
              tone: CatchNoticeTone.warning,
              icon: CatchIcons.locked,
              body: function.status == ProgramFunctionStatus.cancelled
                  ? l10n.hostStaffDoorCancelled
                  : l10n.hostStaffDoorClosed,
            ),
          CatchStack(
            children: [
              CatchSearchField(
                key: const ValueKey<String>('staff-door-search'),
                copy: catchSearchFieldCopy(l10n),
                value: state.query,
                placeholder: l10n.hostStaffDoorSearch,
                semanticLabel: l10n.hostStaffDoorSearchLabel,
                contractExemption:
                    'Client-side filter over the loaded door rows; never '
                    'persisted.',
                onChanged: onSearch,
              ),
              CatchPageTabBar<StaffDoorFilter>.segmented(
                selected: state.filter,
                onChanged: onFilter,
                label: l10n.hostStaffDoorShow,
                options: [
                  for (final filter in StaffDoorFilter.values)
                    CatchOption(
                      value: filter,
                      label: switch (filter) {
                        StaffDoorFilter.expected => l10n.hostStaffDoorExpected,
                        StaffDoorFilter.checkedIn => l10n.hostStaffDoorIn,
                        StaffDoorFilter.walkIns => l10n.hostStaffDoorWalkInsTab,
                      },
                      count: state.countOf(filter),
                    ),
                ],
              ),
            ],
          ),
          CatchSection(
            title: l10n.hostStaffJobsLinkGuests,
            action: CatchSectionAction(
              label: l10n.hostStaffListUpdate,
              onPressed: state.moved ? onUpdate : null,
            ),
            empty: state.query.trim().isNotEmpty
                ? l10n.hostStaffDoorNoMatch
                : switch (state.filter) {
                    StaffDoorFilter.expected =>
                      state.countOf(StaffDoorFilter.checkedIn) > 0
                          ? l10n.doorEmptyArriving
                          : l10n.doorEmptyNoGuests,
                    StaffDoorFilter.checkedIn => l10n.doorEmpty,
                    StaffDoorFilter.walkIns => l10n.doorEmptyWalkIns,
                  },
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

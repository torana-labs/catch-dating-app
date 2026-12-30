import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guest groups: each with its kind, how many guests and the hotel its
/// guests stay at, New group, and a tap to change or delete one. Null
/// [onEditGroup] shows them read-only.
class ProgramGuestGroupsSection extends StatelessWidget {
  const ProgramGuestGroupsSection({
    super.key,
    required this.groups,
    required this.hotels,
    this.onEditGroup,
    this.error,
    this.onRetry,
  });

  /// Null until they are read, which is not the same as having none.
  final List<ProgramGuestGroupRow>? groups;
  final List<ProgramHotel> hotels;

  /// Opens a group, or a new group for null.
  final ValueChanged<ProgramGuestGroupRow?>? onEditGroup;

  /// Why the groups could not be read, and reading them again.
  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edit = onEditGroup;
    final groups = this.groups;
    const key = ValueKey<String>('host-programme-groups');
    if (groups == null) {
      return error == null
          ? CatchSection.loading(
              key: key,
              title: l10n.programsGuestsGroupsTitle,
            )
          : CatchSection.failed(
              key: key,
              title: l10n.programsGuestsGroupsTitle,
              message: l10n.loadFailedGroups,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetry,
            );
    }
    return CatchSection(
      key: key,
      title: l10n.programsGuestsGroupsTitle,
      // With no group yet, the row that says so makes the first one.
      action: edit == null || groups.isEmpty
          ? null
          : CatchSectionAction(
              label: l10n.programsGuestsGroupNew,
              onPressed: () => edit(null),
            ),
      whenEmpty: edit == null
          ? CatchEmptyReason.fillsItself(
              title: l10n.hostSavedAudiencesEmptyTitle,
            )
          : CatchEmptyReason.firstUse(
              title: l10n.hostSavedAudiencesEmptyTitle,
              action: CatchEmptyAction(
                key: const ValueKey<String>('host-programme-group-new'),
                label: l10n.hostPeopleGroupNew,
                onPressed: () => edit(null),
              ),
            ),
      children: [
        for (final group in groups)
          CatchIndexRow(
            key: ValueKey<String>('host-programme-group-${group.groupId}'),
            title: group.label,
            titleMaxLines: 2,
            subtitle: [
              group.dimension,
              l10n.programsGuestsGroupMembers(count: group.memberCount),
              if (group.hotelId case final hotelId?)
                l10n.programsGuestsGroupHotelSummary(
                  hotel:
                      hotels
                          .where((hotel) => hotel.hotelId == hotelId)
                          .firstOrNull
                          ?.name ??
                      l10n.programsGuestsHotelUnavailable,
                ),
            ].join(' · '),
            onTap: edit == null ? null : () => edit(group),
            end: edit != null
                ? const CatchRowEnd.opens()
                : const CatchRowEnd.none(),
          ),
      ],
    );
  }
}

/// Guests who belong to no household, each with their answer for every
/// function and a tap to change those answers.
class ProgramNoHouseholdSection extends StatelessWidget {
  const ProgramNoHouseholdSection({
    super.key,
    required this.state,
    required this.guests,
    this.onEditGuest,
  });

  final HostProgramState state;
  final CatchFilled<ProgramGuestRow> guests;
  final ValueChanged<ProgramGuestRow>? onEditGuest;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edit = onEditGuest;
    return CatchSection(
      key: const ValueKey<String>('host-programme-no-household'),
      title: l10n.programsGuestsNoHousehold,
      children: [
        for (final guest in guests)
          CatchIndexRow(
            key: ValueKey<String>('host-programme-guest-${guest.guestId}'),
            title: guest.displayName,
            footer: CatchStack.gridLine(
              gap: CatchStackGap.g4,
              children: [
                for (final function in state.functions)
                  programReplyBadge(l10n, state.reply(guest, function)),
              ],
            ),
            onTap: edit == null ? null : () => edit(guest),
            end: edit != null
                ? const CatchRowEnd.opens()
                : const CatchRowEnd.none(),
          ),
      ],
    );
  }
}

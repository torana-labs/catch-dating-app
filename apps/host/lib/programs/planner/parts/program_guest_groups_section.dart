import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_text.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guest groups: each with how many guests and the hotel its
/// guests stay at, New group, and a tap to change or delete one. Null
/// [onEditGroup] shows them read-only.
class ProgramGuestGroupsSection extends StatelessWidget {
  const ProgramGuestGroupsSection({
    super.key,
    required this.groups,
    required this.hotels,
    this.onEditGroup,
  });

  /// Null until they are read, which is not the same as having none.
  final List<ProgramGuestGroupRow>? groups;
  final List<ProgramHotel> hotels;

  /// Opens a group, or a new group for null.
  final ValueChanged<ProgramGuestGroupRow?>? onEditGroup;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final edit = onEditGroup;
    return CatchSection(
      key: const ValueKey<String>('host-programme-groups'),
      title: l10n.programsGuestsGroupsTitle,
      action: edit == null
          ? null
          : CatchSectionAction(
              label: l10n.programsGuestsGroupNew,
              onPressed: () => edit(null),
            ),
      empty: groups == null ? null : l10n.programsGuestsGroupsEmpty,
      children: [
        for (final group in groups ?? const <ProgramGuestGroupRow>[])
          CatchIndexRow(
            key: ValueKey<String>('host-programme-group-${group.groupId}'),
            title: group.label,
            titleMaxLines: 2,
            subtitle: [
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
    this.names,
    this.onEditGuest,
  });

  final HostProgramState state;
  final List<ProgramGuestRow> guests;

  /// The functions, where the grid has no room: the answers are then in words.
  final List<String>? names;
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
            footer: names != null
                ? ProgramReplyText(
                    names: names!,
                    replies: [
                      for (final function in state.functions)
                        state.reply(guest, function),
                    ],
                  )
                : CatchStack.gridLine(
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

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

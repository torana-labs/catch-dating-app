import 'package:catch_host_app/programs/planner/parts/program_guest_groups_section.dart';
import 'package:catch_host_app/programs/planner/parts/program_household_reply_row.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guest list on an expanded window: People or Households and the reply
/// filter over one table (the name, one badge column per function, side and
/// groups), the reply key, then the guest groups. Households also offers
/// the ones worth making and lists the guests who have none.
class HostProgramGuestsDesktopBody extends StatelessWidget {
  const HostProgramGuestsDesktopBody({
    super.key,
    required this.state,
    required this.layout,
    required this.onLayout,
    required this.filter,
    required this.onFilter,
    required this.onOpenHousehold,
    required this.onRetry,
    this.groups,
    this.onAddGuests,
    this.onOpenGuest,
    this.onNewHousehold,
    this.onEditGroup,
  });

  final HostProgramState state;
  final HostProgramGuestLayout layout;
  final ValueChanged<HostProgramGuestLayout> onLayout;
  final HostProgramGuestFilter filter;
  final ValueChanged<HostProgramGuestFilter> onFilter;
  final ValueChanged<HostProgramHousehold> onOpenHousehold;
  final VoidCallback onRetry;

  /// Every guest group, empty ones included.
  final List<ProgramGuestGroupRow>? groups;

  /// Opens the page for adding guests, offered here while there are none;
  /// the header holds it after that.
  final VoidCallback? onAddGuests;

  /// Opens a guest's answers and details.
  final ValueChanged<ProgramGuestRow>? onOpenGuest;

  /// Opens a new household, started from a suggestion when one was tapped.
  final ValueChanged<HostProgramHouseholdSuggestion?>? onNewHousehold;

  /// Opens a group to change or delete it, or a new group for null.
  final ValueChanged<ProgramGuestGroupRow?>? onEditGroup;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.guestsStatus != HostProgramStatus.ready) {
      return HostProgramStateBody(status: state.guestsStatus, onRetry: onRetry);
    }
    final functions = state.functions;
    final people = state.people;
    final households = state.households;
    final byHousehold = layout == HostProgramGuestLayout.households;
    if (people.isEmpty) {
      return CatchPageBody.screen(
        child: CatchEmptyState(
          icon: CatchIcons.people,
          title: l10n.programsGuestsEmptyTitle,
          message: onAddGuests == null
              ? null
              : l10n.hostProgramGuestsEmptyMessage,
        ),
      );
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        HostProgramGuestFilterTabBar(
          state: state,
          layout: layout,
          onLayout: onLayout,
          filter: filter,
          onFilter: onFilter,
        ),
        if (byHousehold)
          ProgramHouseholdSuggestionsSection(
            state: state,
            onNewHousehold: onNewHousehold,
          ),
        if (byHousehold && onNewHousehold != null)
          CatchButton(
            key: const ValueKey<String>('host-program-household-new'),
            label: l10n.hostProgramHouseholdNew,
            variant: CatchButtonVariant.secondary,
            onPressed: () => onNewHousehold!(null),
          ),
        if (!byHousehold || households.isNotEmpty)
          CatchSurface(
            block: CatchSurfaceBlock.floating,
            child: CatchTable(
              label: byHousehold
                  ? l10n.hostProgramGuestsHouseholds
                  : l10n.hostProgramGuestsPeople,
              columns: [
                CatchTableColumn(
                  label: byHousehold
                      ? l10n.hostProgramGuestsColumnHousehold
                      : l10n.hostProgramGuestsColumnGuest,
                  variant: CatchTableColumnVariant.title,
                  flex: 3,
                ),
                byHousehold
                    ? CatchTableColumn(
                        label: l10n.hostProgramStatGuests,
                        variant: CatchTableColumnVariant.number,
                      )
                    : CatchTableColumn(
                        label: l10n.hostProgramGuestsColumnHousehold,
                        flex: 2,
                      ),
                for (final function in functions)
                  CatchTableColumn(
                    label: function.name,
                    variant: CatchTableColumnVariant.badge,
                  ),
                CatchTableColumn(
                  label: l10n.hostProgramGuestsColumnGroups,
                  flex: 3,
                ),
              ],
              children: [
                if (byHousehold)
                  for (final household in state.filtered(filter))
                    CatchTableRow.cells(
                      key: ValueKey<String>(
                        'host-programme-row-${household.id}',
                      ),
                      onTap: () => onOpenHousehold(household),
                      cells: [
                        CatchTableCell.title(household.label),
                        CatchTableCell.number(household.members.length),
                        for (final cell in household.cells)
                          CatchTableCell.badge(programCellBadge(l10n, cell)),
                        CatchTableCell.text(
                          household.groups.join(' · '),
                          tone: CatchTableCellTone.secondary,
                        ),
                      ],
                    )
                else
                  for (final person in state.filteredPeople(filter))
                    CatchTableRow.cells(
                      key: ValueKey<String>(
                        'host-programme-guest-${person.guest.guestId}',
                      ),
                      onTap: switch (onOpenGuest) {
                        final open? => () => open(person.guest),
                        null => null,
                      },
                      cells: [
                        CatchTableCell.title(person.guest.displayName),
                        CatchTableCell.text(
                          person.household ?? '',
                          tone: CatchTableCellTone.secondary,
                        ),
                        for (final reply in person.replies)
                          CatchTableCell.badge(programReplyBadge(l10n, reply)),
                        CatchTableCell.text(
                          person.groups.join(' · '),
                          tone: CatchTableCellTone.secondary,
                        ),
                      ],
                    ),
              ],
            ),
          ),
        if (byHousehold && functions.isNotEmpty) const ProgramReplyKeyRow(),
        if (byHousehold && households.isNotEmpty)
          CatchText(
            l10n.hostProgramGuestsShowing(
              shown: state.filtered(filter).length,
              total: households.length,
            ),
            variant: CatchTextVariant.bodyMeta,
            tone: CatchTextTone.secondary,
          ),
        if (state.unaffiliated case final unaffiliated
            when byHousehold && unaffiliated.isNotEmpty)
          ProgramNoHouseholdSection(
            state: state,
            guests: unaffiliated,
            onEditGuest: onOpenGuest,
          ),
        ProgramGuestGroupsSection(
          groups: groups,
          hotels: state.detail?.hotels ?? const <ProgramHotel>[],
          onEditGroup: onEditGroup,
        ),
      ],
    );
  }
}

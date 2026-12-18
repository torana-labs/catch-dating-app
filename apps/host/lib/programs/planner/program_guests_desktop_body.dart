import 'package:catch_dating_app/contexts/programmes/domain/program_models.dart';
import 'package:catch_host_app/programs/planner/parts/program_guest_groups_section.dart';
import 'package:catch_host_app/programs/planner/parts/program_household_reply_row.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_badge.dart';
import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guest list on an expanded window: the views and filters over the
/// household table (household, guests, one badge column per function,
/// side and groups), the reply key and how many are shown, then the guests
/// with no household and the guest groups.
class HostProgramGuestsDesktopBody extends StatelessWidget {
  const HostProgramGuestsDesktopBody({
    super.key,
    required this.state,
    required this.filter,
    required this.onFilter,
    required this.onOpenHousehold,
    required this.onRetry,
    this.groups = const <ProgramGuestGroupRow>[],
    this.onEditGuest,
    this.onEditGroup,
  });

  final HostProgramState state;
  final HostProgramGuestFilter filter;
  final ValueChanged<HostProgramGuestFilter> onFilter;
  final ValueChanged<HostProgramHousehold> onOpenHousehold;
  final VoidCallback onRetry;

  /// Every guest group, empty ones included.
  final List<ProgramGuestGroupRow> groups;

  /// Opens a guest's answers (for a guest with no household).
  final ValueChanged<ProgramGuestRow>? onEditGuest;

  /// Opens a group to change or delete it, or a new group for null.
  final ValueChanged<ProgramGuestGroupRow?>? onEditGroup;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (state.status != HostProgramStatus.ready || state.guests == null) {
      return HostProgramStateBody(
        status: state.status == HostProgramStatus.ready && state.error != null
            ? HostProgramStatus.error
            : state.status == HostProgramStatus.ready
            ? HostProgramStatus.loading
            : state.status,
        onRetry: onRetry,
      );
    }
    final functions = state.functions;
    final households = state.households;
    final shown = state.filtered(filter);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        HostProgramGuestFilterTabBar(
          state: state,
          filter: filter,
          onFilter: onFilter,
        ),
        CatchSurface(
          block: CatchSurfaceBlock.floating,
          child: CatchTable(
            label: l10n.hostProgramGuestsGridTitle,
            columns: [
              CatchTableColumn(
                label: l10n.hostProgramGuestsColumnHousehold,
                variant: CatchTableColumnVariant.title,
                flex: 3,
              ),
              CatchTableColumn(
                label: l10n.hostProgramStatGuests,
                variant: CatchTableColumnVariant.number,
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
              for (final household in shown)
                CatchTableRow.cells(
                  key: ValueKey<String>('host-programme-row-${household.id}'),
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
                ),
            ],
          ),
        ),
        const ProgramReplyKeyRow(),
        CatchText(
          l10n.hostProgramGuestsShowing(
            shown: shown.length,
            total: households.length,
          ),
          variant: CatchTextVariant.bodyMeta,
          tone: CatchTextTone.secondary,
        ),
        if (state.unaffiliated case final unaffiliated
            when unaffiliated.isNotEmpty)
          ProgramNoHouseholdSection(
            state: state,
            guests: unaffiliated,
            onEditGuest: onEditGuest,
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

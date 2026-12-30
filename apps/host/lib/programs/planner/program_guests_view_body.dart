import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_guests_desktop_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the Guests view reads beyond the program: the groups and
/// households as they change.
class HostProgramGuestsReads {
  const HostProgramGuestsReads({
    required this.groups,
    required this.households,
    this.groupsError,
  });

  /// Null until they are read, which is not the same as having none.
  final List<ProgramGuestGroupRow>? groups;
  final List<ProgramHouseholdRow> households;

  /// Why the groups could not be read; [groups] is null then.
  final Object? groupsError;
}

/// What the Guests view does; the program screen runs each one.
class HostProgramGuestsActions {
  const HostProgramGuestsActions({
    required this.onOpenHousehold,
    required this.onAddGuests,
    required this.onImportGuests,
    required this.onRetry,
    required this.onRetryGroups,
    required this.onOpenGuest,
    required this.onNewHousehold,
    required this.onEditGroup,
    this.onPickContacts,
  });

  final ValueChanged<HostProgramHousehold> onOpenHousehold;
  final VoidCallback onAddGuests;

  /// Adds guests from a file.
  final VoidCallback onImportGuests;

  /// Adds guests from this phone's contacts; null when this person cannot.
  final VoidCallback? onPickContacts;
  final VoidCallback onRetry;
  final VoidCallback onRetryGroups;
  final ValueChanged<ProgramGuestRow> onOpenGuest;

  /// Opens a new household, started from a suggestion when one was tapped.
  final ValueChanged<HostProgramHouseholdSuggestion?> onNewHousehold;
  final ValueChanged<ProgramGuestGroupRow?> onEditGroup;
}

/// The program's Guests view: every person, or every household, with the
/// answer for each function, as a list on a phone (RbHostProgramGuests) and a
/// grid on an expanded window (RbHostProgramDesktop). An archived program reads only.
class HostProgramGuestsViewBody extends StatelessWidget {
  const HostProgramGuestsViewBody({
    super.key,
    required this.state,
    required this.reads,
    required this.actions,
    required this.layout,
    required this.onLayout,
    required this.filter,
    required this.onFilter,
  });

  final HostProgramState state;
  final HostProgramGuestsReads reads;
  final HostProgramGuestsActions actions;
  final HostProgramGuestLayout layout;
  final ValueChanged<HostProgramGuestLayout> onLayout;
  final HostProgramGuestFilter filter;
  final ValueChanged<HostProgramGuestFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final archived = state.program?.status == ProgramStatus.archived;
    if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded) {
      return HostProgramGuestsDesktopBody(
        state: state,
        layout: layout,
        onLayout: onLayout,
        filter: filter,
        onFilter: onFilter,
        onOpenHousehold: actions.onOpenHousehold,
        onRetry: actions.onRetry,
        groups: reads.groups,
        groupsError: reads.groupsError,
        onRetryGroups: actions.onRetryGroups,
        onAddGuests: archived ? null : actions.onAddGuests,
        onImportGuests: archived ? null : actions.onImportGuests,
        onOpenGuest: archived ? null : actions.onOpenGuest,
        onNewHousehold: archived ? null : actions.onNewHousehold,
        onEditGroup: archived ? null : actions.onEditGroup,
      );
    }
    return HostProgramGuestsBody(
      state: state,
      layout: layout,
      onLayout: onLayout,
      filter: filter,
      onFilter: onFilter,
      onAddGuests: archived ? null : actions.onAddGuests,
      onImportGuests: archived ? null : actions.onImportGuests,
      onPickContacts: archived ? null : actions.onPickContacts,
      onOpenHousehold: actions.onOpenHousehold,
      onRetry: actions.onRetry,
      groups: reads.groups,
      groupsError: reads.groupsError,
      onRetryGroups: actions.onRetryGroups,
      onOpenGuest: archived ? null : actions.onOpenGuest,
      onNewHousehold: archived ? null : actions.onNewHousehold,
      onEditGroup: archived ? null : actions.onEditGroup,
    );
  }

  /// The view's header button on an expanded window, where the grid leaves
  /// no room for actions: Add guests, for a program still open to them. With
  /// nobody on the list the page offers the ways to start instead.
  static CatchTopBarButton? headerButton(
    BuildContext context, {
    required HostProgramState state,
    required HostProgramGuestsActions actions,
  }) =>
      state.program?.status == ProgramStatus.archived ||
          (state.guests?.guests.isEmpty ?? false)
      ? null
      : CatchTopBarButton(
          key: const ValueKey<String>('host-programme-guests-add'),
          label: context.l10n.hostProgramAddGuests,
          onPressed: actions.onAddGuests,
        );
}

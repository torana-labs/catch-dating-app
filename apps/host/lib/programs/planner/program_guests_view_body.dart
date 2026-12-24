import 'package:catch_host_app/programs/planner/program_guests_body.dart';
import 'package:catch_host_app/programs/planner/program_guests_desktop_body.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the Guests view reads beyond the program: the groups and
/// households as they change, and whether this manager may import phone
/// contacts (a fresh work-access read for a live wedding).
class HostProgramGuestsReads {
  const HostProgramGuestsReads({
    required this.groups,
    required this.households,
    required this.phoneImport,
    this.phoneImportFailure,
  });

  /// Null until they are read, which is not the same as having none.
  final List<ProgramGuestGroupRow>? groups;
  final List<ProgramHouseholdRow> households;
  final bool phoneImport;
  final String? phoneImportFailure;
}

/// What the Guests view does; the program screen runs each one.
class HostProgramGuestsActions {
  const HostProgramGuestsActions({
    required this.onOpenHousehold,
    required this.onImport,
    required this.onImportContacts,
    required this.onRetry,
    required this.onRetryAccess,
    required this.onAddGuest,
    required this.onEditGuest,
    required this.onEditGroup,
    required this.onShareWithFamily,
  });

  final ValueChanged<HostProgramHousehold> onOpenHousehold;
  final VoidCallback onImport;
  final VoidCallback onImportContacts;
  final VoidCallback onRetry;
  final VoidCallback onRetryAccess;
  final VoidCallback onAddGuest;
  final ValueChanged<ProgramGuestRow> onEditGuest;
  final ValueChanged<ProgramGuestGroupRow?> onEditGroup;
  final VoidCallback onShareWithFamily;
}

/// The program's Guests view: every household with its answer for each
/// function, as a list on a phone (RbHostProgramGuests) and a grid on an
/// expanded window (RbHostProgramDesktop). An archived program reads only.
class HostProgramGuestsViewBody extends StatelessWidget {
  const HostProgramGuestsViewBody({
    super.key,
    required this.state,
    required this.reads,
    required this.actions,
    required this.filter,
    required this.onFilter,
  });

  final HostProgramState state;
  final HostProgramGuestsReads reads;
  final HostProgramGuestsActions actions;
  final HostProgramGuestFilter filter;
  final ValueChanged<HostProgramGuestFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final archived = state.program?.status == ProgramStatus.archived;
    if (CatchRootScope.sizeClassOf(context) == CatchWindowSize.expanded) {
      return HostProgramGuestsDesktopBody(
        state: state,
        filter: filter,
        onFilter: onFilter,
        onOpenHousehold: actions.onOpenHousehold,
        onRetry: actions.onRetry,
        groups: reads.groups,
        onEditGuest: archived ? null : actions.onEditGuest,
        onEditGroup: archived ? null : actions.onEditGroup,
      );
    }
    return HostProgramGuestsBody(
      state: state,
      filter: filter,
      onFilter: onFilter,
      onImport: actions.onImport,
      onOpenHousehold: actions.onOpenHousehold,
      onRetry: actions.onRetry,
      onPhoneImport: reads.phoneImport ? actions.onImportContacts : null,
      phoneImportFailure: reads.phoneImportFailure,
      onRetryPhoneImport: actions.onRetryAccess,
      groups: reads.groups,
      onAddGuest: archived ? null : actions.onAddGuest,
      onEditGuest: archived ? null : actions.onEditGuest,
      onEditGroup: archived ? null : actions.onEditGroup,
    );
  }

  /// The view's header button on an expanded window, where the grid leaves
  /// no room for actions: Add guests.
  static CatchTopBarButton headerButton(
    BuildContext context, {
    required HostProgramGuestsActions actions,
  }) => CatchTopBarButton(
    key: const ValueKey<String>('host-programme-guests-import'),
    label: context.l10n.hostProgramAddGuests,
    onPressed: actions.onImport,
  );

  /// The view's other header actions on an expanded window, first in the
  /// screen's More menu: Add a guest, Choose phone contacts and Share with the
  /// family. Each item runs its own action.
  static List<CatchMenuItem<Object>> headerMenuItems(
    BuildContext context, {
    required HostProgramState state,
    required HostProgramGuestsReads reads,
    required HostProgramGuestsActions actions,
  }) {
    final l10n = context.l10n;
    return [
      if (state.program?.status != ProgramStatus.archived)
        CatchMenuItem<Object>(
          value: 'host-programme-guests-add',
          label: l10n.programsGuestsAddGuest,
          icon: CatchIcons.addPerson,
          onSelected: (_) => actions.onAddGuest(),
        ),
      if (reads.phoneImport)
        CatchMenuItem<Object>(
          value: 'program-guests-phone-import',
          label: l10n.phoneImportChooseContacts,
          icon: CatchIcons.phone,
          onSelected: (_) => actions.onImportContacts(),
        ),
      CatchMenuItem<Object>(
        value: 'host-programme-share-family',
        label: l10n.hostProgramShareFamily,
        icon: CatchIcons.share,
        onSelected: (_) => actions.onShareWithFamily(),
      ),
    ];
  }
}

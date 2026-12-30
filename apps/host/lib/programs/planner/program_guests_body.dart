import 'package:catch_host_app/programs/planner/parts/program_guest_groups_section.dart';
import 'package:catch_host_app/programs/planner/parts/program_guest_reply_row.dart';
import 'package:catch_host_app/programs/planner/parts/program_household_reply_row.dart';
import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_state_body.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guest list on a phone in board order: how many guests, Add guests,
/// People or Households and the reply filter, then every person, or every
/// household with the reply key and the ones worth making, and the guest
/// groups with their hotels. With nobody on it, the ways to start are all
/// there is.
class HostProgramGuestsBody extends StatelessWidget {
  const HostProgramGuestsBody({
    super.key,
    required this.state,
    required this.layout,
    required this.onLayout,
    required this.filter,
    required this.onFilter,
    required this.onOpenHousehold,
    required this.onRetry,
    this.groups,
    this.groupsError,
    this.onRetryGroups,
    this.onAddGuests,
    this.onImportGuests,
    this.onPickContacts,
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

  /// Why the groups could not be read, and reading them again.
  final Object? groupsError;
  final VoidCallback? onRetryGroups;

  /// Opens the page for adding guests; null hides it.
  final VoidCallback? onAddGuests;

  /// Adds guests from a file.
  final VoidCallback? onImportGuests;

  /// Adds guests from this phone's contacts; null when this person cannot.
  final VoidCallback? onPickContacts;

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
      return HostProgramStateBody(
        status: state.guestsStatus,
        title: l10n.loadFailedTheGuestList,
        error: state.error,
        onRetry: onRetry,
      );
    }
    final add = onAddGuests == null
        ? null
        : CatchButton(
            key: const ValueKey<String>('host-programme-guests-add'),
            label: l10n.hostProgramAddGuests,
            variant: CatchButtonVariant.secondary,
            leading: CatchIcon(CatchIcons.addPerson),
            fullWidth: true,
            onPressed: onAddGuests,
          );
    if (state.guests!.guests.isEmpty) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(
          hostProgramNoGuestsYet(
            l10n,
            onAdd: onAddGuests,
            onImport: onImportGuests,
            onPickContacts: onPickContacts,
          ),
          icon: CatchIcons.people,
        ),
      );
    }
    final functions = state.functions;
    final waiting = state.filteredPeople(HostProgramGuestFilter.noReply).length;
    final byHousehold = layout == HostProgramGuestLayout.households;
    final people = CatchFilled.of(state.filteredPeople(filter));
    final households = CatchFilled.of(state.filtered(filter));
    // Nothing under the filter, so the page is only that.
    final noMatch = byHousehold
        ? households == null && state.households.isNotEmpty
        : people == null;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      body: noMatch
          ? CatchEmptyState.because(
              hostProgramNobodyMatches(l10n, onFilter: onFilter),
              icon: CatchIcons.search,
            )
          : null,
      children: [
        CatchStack(
          gap: CatchStackGap.g4,
          children: [
            CatchText(
              l10n.hostProgramGuestCount(count: state.guests!.guests.length),
              variant: CatchTextVariant.pageTitle,
            ),
            CatchText(
              functions.isEmpty
                  ? l10n.hostProgramGuestsHouseholdCount(
                      households: state.households.length,
                    )
                  : l10n.hostProgramGuestsPeopleSummary(
                      households: state.households.length,
                      waiting: waiting,
                    ),
              variant: CatchTextVariant.bodySmall,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        ?add,
        HostProgramGuestFilterTabBar(
          state: state,
          layout: layout,
          onLayout: onLayout,
          filter: filter,
          onFilter: onFilter,
        ),
        if (noMatch)
          ...const <Widget>[]
        else if (byHousehold) ...[
          if (functions.isNotEmpty) const ProgramReplyKeyRow(),
          ProgramHouseholdSuggestionsSection(
            state: state,
            onNewHousehold: onNewHousehold,
          ),
          CatchSection(
            title: l10n.hostProgramGuestsHouseholds,
            action: switch (onNewHousehold) {
              final create? when households != null => CatchSectionAction(
                label: l10n.hostProgramHouseholdNew,
                onPressed: () => create(null),
              ),
              _ => null,
            },
            whenEmpty: hostProgramNoHouseholdsYet(
              l10n,
              onNewHousehold: onNewHousehold,
            ),
            children: [
              if (households != null && functions.isNotEmpty)
                ProgramGridHeader(names: [for (final f in functions) f.name]),
              for (final household
                  in households ?? const <HostProgramHousehold>[])
                ProgramHouseholdReplyRow(
                  key: ValueKey<String>(
                    'host-programme-household-${household.id}',
                  ),
                  household: household,
                  onTap: () => onOpenHousehold(household),
                ),
            ],
          ),
          if (CatchFilled.of(state.unaffiliated) case final guests?)
            ProgramNoHouseholdSection(
              state: state,
              guests: guests,
              onEditGuest: onOpenGuest,
            ),
        ] else if (people != null)
          CatchSection(
            children: [
              if (functions.isNotEmpty)
                ProgramGridHeader(names: [for (final f in functions) f.name]),
              for (final person in people)
                ProgramGuestReplyRow(
                  key: ValueKey<String>(
                    'host-programme-guest-${person.guest.guestId}',
                  ),
                  person: person,
                  onTap: switch (onOpenGuest) {
                    final open? => () => open(person.guest),
                    null => null,
                  },
                ),
            ],
          ),
        if (!noMatch)
          ProgramGuestGroupsSection(
            groups: groups,
            error: groupsError,
            onRetry: onRetryGroups,
            hotels: state.detail?.hotels ?? const <ProgramHotel>[],
            onEditGroup: onEditGroup,
          ),
      ],
    );
  }
}

/// Why the guest list is empty: the ways to start it, or only that it is,
/// for a program nobody can be added to any more.
CatchEmptyReason hostProgramNoGuestsYet(
  AppLocalizations l10n, {
  required VoidCallback? onAdd,
  required VoidCallback? onImport,
  VoidCallback? onPickContacts,
}) {
  if (onAdd == null || onImport == null) {
    return CatchEmptyReason.fillsItself(title: l10n.programsGuestsEmptyTitle);
  }
  final names = CatchEmptyWay(
    key: const ValueKey<String>('host-programme-guests-add'),
    icon: CatchIcons.addPerson,
    title: l10n.emptyGuestsWayAddNames,
    message: l10n.emptyGuestsWayAddNamesBody,
    onTap: onAdd,
  );
  final contacts = onPickContacts == null
      ? null
      : CatchEmptyWay(
          key: const ValueKey<String>('host-programme-guests-contacts'),
          icon: CatchIcons.phone,
          title: l10n.emptyGuestsWayPickFromYourContacts,
          message: l10n.emptyGuestsWayPickFromYourContactsBody,
          onTap: onPickContacts,
        );
  return CatchEmptyReason.waysToStart(
    title: l10n.programsGuestsEmptyTitle,
    message: l10n.emptyGuestsBody,
    waysTitle: contacts == null
        ? l10n.emptyGuestsOnAWideScreenWaysTitle
        : l10n.emptyPeopleWaysTitle,
    first: CatchEmptyWay(
      key: const ValueKey<String>('host-programme-guests-import'),
      icon: CatchIcons.upload,
      title: l10n.emptyGuestsWayImportAGuestList,
      message: l10n.emptyGuestsWayImportAGuestListBody,
      onTap: onImport,
    ),
    second: contacts ?? names,
    others: [if (contacts != null) names],
  );
}

/// Why no household shows, and making the first one.
CatchEmptyReason hostProgramNoHouseholdsYet(
  AppLocalizations l10n, {
  required ValueChanged<HostProgramHouseholdSuggestion?>? onNewHousehold,
}) => onNewHousehold == null
    ? CatchEmptyReason.fillsItself(title: l10n.emptyGuestsHouseholdsTitle)
    : CatchEmptyReason.firstUse(
        title: l10n.emptyGuestsHouseholdsTitle,
        action: CatchEmptyAction(
          key: const ValueKey<String>('host-program-household-new'),
          label: l10n.emptyGuestsHouseholdsAction,
          onPressed: () => onNewHousehold(null),
        ),
      );

/// Nobody under the reply filter, and the way back to everyone.
CatchEmptyReason hostProgramNobodyMatches(
  AppLocalizations l10n, {
  required ValueChanged<HostProgramGuestFilter> onFilter,
}) => CatchEmptyReason.noMatch(
  title: l10n.emptyGuestsFilterWithNoMatchTitle,
  clear: CatchEmptyAction(
    key: const ValueKey<String>('host-programme-guests-show-all'),
    label: l10n.emptyEventGuestsLabelWithNoMatchAction,
    onPressed: () => onFilter(HostProgramGuestFilter.all),
  ),
);

/// People or Households, and No reply to list only the ones waited on.
class HostProgramGuestFilterTabBar extends StatelessWidget {
  const HostProgramGuestFilterTabBar({
    super.key,
    required this.state,
    required this.layout,
    required this.onLayout,
    required this.filter,
    required this.onFilter,
  });

  final HostProgramState state;
  final HostProgramGuestLayout layout;
  final ValueChanged<HostProgramGuestLayout> onLayout;
  final HostProgramGuestFilter filter;
  final ValueChanged<HostProgramGuestFilter> onFilter;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final waiting = filter == HostProgramGuestFilter.noReply;
    return CatchStack(
      direction: CatchStackDirection.row,
      gap: CatchStackGap.g6,
      wrap: true,
      children: [
        for (final value in HostProgramGuestLayout.values)
          CatchChip.choice(
            key: ValueKey<String>('host-program-guests-${value.name}'),
            label: switch (value) {
              HostProgramGuestLayout.people => l10n.hostProgramGuestsPeople,
              HostProgramGuestLayout.households =>
                l10n.hostProgramGuestsHouseholds,
            },
            count: switch (value) {
              HostProgramGuestLayout.people => state.people.length,
              HostProgramGuestLayout.households => state.households.length,
            },
            selected: layout == value,
            mode: CatchChipMode.single,
            size: CatchChipSize.sm,
            onPressed: () => onLayout(value),
          ),
        if (state.functions.isNotEmpty)
          CatchChip.choice(
            key: const ValueKey<String>('host-programme-filter-noReply'),
            label: l10n.hostProgramKeyNoReply,
            count: switch (layout) {
              HostProgramGuestLayout.people =>
                state.filteredPeople(HostProgramGuestFilter.noReply).length,
              HostProgramGuestLayout.households =>
                state.filtered(HostProgramGuestFilter.noReply).length,
            },
            selected: waiting,
            mode: CatchChipMode.multiple,
            size: CatchChipSize.sm,
            onPressed: () => onFilter(
              waiting
                  ? HostProgramGuestFilter.all
                  : HostProgramGuestFilter.noReply,
            ),
          ),
      ],
    );
  }
}

/// People with no household who share a phone number or a last name. A tap
/// opens a new household with them in it; nothing is grouped before Save.
class ProgramHouseholdSuggestionsSection extends StatelessWidget {
  const ProgramHouseholdSuggestionsSection({
    super.key,
    required this.state,
    required this.onNewHousehold,
  });

  final HostProgramState state;
  final ValueChanged<HostProgramHouseholdSuggestion?>? onNewHousehold;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final create = onNewHousehold;
    final suggestions = create == null
        ? null
        : CatchFilled.of(state.householdSuggestions.take(5).toList());
    if (suggestions == null) return const SizedBox.shrink();
    return CatchSection(
      title: l10n.hostProgramHouseholdSuggestions,
      note: l10n.hostProgramHouseholdSuggestionsNote,
      children: [
        for (final suggestion in suggestions)
          CatchIndexRow(
            key: ValueKey<String>(
              'host-program-suggestion-${suggestion.guests.first.guestId}',
            ),
            title: switch (suggestion.lastName) {
              final name? => l10n.hostProgramHouseholdSuggestedName(name: name),
              null => l10n.hostProgramHouseholdNew,
            },
            subtitle: [
              for (final guest in suggestion.guests) guest.displayName,
            ].join(', '),
            onTap: () => create!(suggestion),
            end: const CatchRowEnd.opens(),
          ),
      ],
    );
  }
}

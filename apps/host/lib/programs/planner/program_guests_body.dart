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
/// groups with their hotels. With nobody on it, Add guests is the only
/// thing to do.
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

  /// Opens the page for adding guests; null hides it.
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
        children: [
          CatchEmptyState(
            icon: CatchIcons.people,
            title: l10n.programsGuestsEmptyTitle,
            message: add == null ? null : l10n.hostProgramGuestsEmptyMessage,
          ),
          ?add,
        ],
      );
    }
    final functions = state.functions;
    final waiting = state.filteredPeople(HostProgramGuestFilter.noReply).length;
    final byHousehold = layout == HostProgramGuestLayout.households;
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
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
        if (byHousehold) ...[
          if (functions.isNotEmpty) const ProgramReplyKeyRow(),
          ProgramHouseholdSuggestionsSection(
            state: state,
            onNewHousehold: onNewHousehold,
          ),
          CatchSection(
            title: l10n.hostProgramGuestsHouseholds,
            action: switch (onNewHousehold) {
              final create? => CatchSectionAction(
                label: l10n.hostProgramHouseholdNew,
                onPressed: () => create(null),
              ),
              null => null,
            },
            empty: state.households.isEmpty
                ? l10n.hostProgramHouseholdsEmpty
                : l10n.hostProgramGuestsFilterEmpty,
            children: [
              if (state.filtered(filter).isNotEmpty && functions.isNotEmpty)
                ProgramGridHeader(names: [for (final f in functions) f.name]),
              for (final household in state.filtered(filter))
                ProgramHouseholdReplyRow(
                  key: ValueKey<String>(
                    'host-programme-household-${household.id}',
                  ),
                  household: household,
                  onTap: () => onOpenHousehold(household),
                ),
            ],
          ),
          if (state.unaffiliated case final guests when guests.isNotEmpty)
            ProgramNoHouseholdSection(
              state: state,
              guests: guests,
              onEditGuest: onOpenGuest,
            ),
        ] else
          CatchSection(
            empty: l10n.hostProgramGuestsFilterEmpty,
            children: [
              if (state.filteredPeople(filter).isNotEmpty &&
                  functions.isNotEmpty)
                ProgramGridHeader(names: [for (final f in functions) f.name]),
              for (final person in state.filteredPeople(filter))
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
        ProgramGuestGroupsSection(
          groups: groups,
          hotels: state.detail?.hotels ?? const <ProgramHotel>[],
          onEditGroup: onEditGroup,
        ),
      ],
    );
  }
}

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
        ? const <HostProgramHouseholdSuggestion>[]
        : state.householdSuggestions.take(5).toList();
    if (suggestions.isEmpty) return const SizedBox.shrink();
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

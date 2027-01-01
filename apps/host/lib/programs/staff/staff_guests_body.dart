import 'package:catch_host_app/programs/planner/parts/program_guest_groups_section.dart';
import 'package:catch_host_app/programs/planner/parts/program_reply_line.dart';
import 'package:catch_host_app/programs/staff/staff_guests_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The guest list for staff: how many guests there are, a search and who has
/// not replied, Add guests for a coordinator, each household with its members
/// and what each one answered (tap a guest to change it) and Share RSVP link,
/// the guests with no household, and the guest groups (editable for a
/// coordinator).
class StaffGuestsBody extends StatefulWidget {
  const StaffGuestsBody({
    super.key,
    required this.state,
    required this.onRetry,
    required this.onEditGuest,
    required this.onShareLink,
    required this.onAddGuests,
    required this.onEditGroup,
    this.sharing = const {},
    this.linkFailures = const {},
  });

  final StaffGuestsState state;
  final VoidCallback onRetry;

  /// Opens a guest's answers, and their details for a coordinator.
  final ValueChanged<ProgramGuestRow> onEditGuest;
  final ValueChanged<ProgramHouseholdRow> onShareLink;
  final VoidCallback onAddGuests;

  /// Opens a group, or a new group for null.
  final ValueChanged<ProgramGuestGroupRow?> onEditGroup;

  /// The households whose RSVP link is being made or waits its turn.
  final Set<String> sharing;

  /// Why a household's link could not be shared, by household.
  final Map<String, String> linkFailures;

  @override
  State<StaffGuestsBody> createState() => _StaffGuestsBodyState();
}

class _StaffGuestsBodyState extends State<StaffGuestsBody> {
  String _search = '';
  bool _waitingOnly = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final state = widget.state;
    return CatchDataBody<StaffGuestsState>(
      data: switch (state.status) {
        StaffGuestsStatus.loading => const CatchData.loading(),
        StaffGuestsStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.staffGuestsErrorTitle,
            message: l10n.hostProgramErrorBody,
            retryLabel: l10n.hostProgramRetry,
            onRetry: widget.onRetry,
          ),
        ),
        StaffGuestsStatus.locked => CatchData.empty(
          CatchEmptyState(
            key: const ValueKey<String>('staff-guests-locked'),
            icon: CatchIcons.locked,
            title: l10n.programsGuestDeskAccessTitle,
            message: l10n.programsGuestDeskAccessMessage,
          ),
        ),
        StaffGuestsStatus.content
            when state.guestCount == 0 && (state.groups ?? const []).isEmpty =>
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.people,
              title: l10n.programsGuestsEmptyTitle,
              message: state.canManage
                  ? l10n.hostProgramGuestsEmptyMessage
                  : null,
              actions: [
                if (state.canManage) ...[
                  CatchButton(
                    key: const ValueKey<String>('staff-guests-add'),
                    label: l10n.hostProgramAddGuests,
                    onPressed: widget.onAddGuests,
                  ),
                  CatchButton(
                    label: l10n.programsGuestsGroupNew,
                    variant: CatchButtonVariant.secondary,
                    onPressed: () => widget.onEditGroup(null),
                  ),
                ],
              ],
            ),
          ),
        StaffGuestsStatus.content => CatchData.ready(state),
      },
      sample: StaffGuestsState.sample,
      sectionsBuilder: (state) {
        final families = state.families(
          search: _search,
          waitingOnly: _waitingOnly,
        );
        return [
          CatchStack(
            children: [
              CatchText(
                l10n.hostProgramGuestCount(count: state.guestCount),
                variant: CatchTextVariant.pageTitle,
              ),
              CatchSearchField(
                key: const ValueKey<String>('staff-guests-search'),
                copy: catchSearchFieldCopy(l10n),
                value: _search,
                contractExemption: 'Local guest list search query.',
                placeholder: l10n.staffGuestsSearch,
                semanticLabel: l10n.staffGuestsSearch,
                onChanged: (value) => setState(() => _search = value),
              ),
              if (state.waitingCount > 0 || _waitingOnly)
                CatchStack(
                  direction: CatchStackDirection.row,
                  children: [
                    CatchChip.selectable(
                      key: const ValueKey<String>('staff-guests-waiting'),
                      label: l10n.hostProgramKeyNoReply,
                      count: state.waitingCount,
                      selected: _waitingOnly,
                      contractExemption:
                          'A filter of this list; nothing is stored.',
                      onChanged: (only) => setState(() => _waitingOnly = only),
                    ),
                  ],
                ),
              if (state.canManage)
                CatchButton(
                  key: const ValueKey<String>('staff-guests-add'),
                  label: l10n.hostProgramAddGuests,
                  variant: CatchButtonVariant.secondary,
                  leading: CatchIcon(CatchIcons.addPerson),
                  fullWidth: true,
                  onPressed: widget.onAddGuests,
                ),
            ],
          ),
          if (families.isEmpty)
            CatchSection(
              empty: state.guestCount == 0
                  ? l10n.programsGuestsEmptyTitle
                  : l10n.staffGuestsNoMatch,
              children: const [],
            ),
          for (final family in families)
            CatchSection(
              key: ValueKey<String>(
                'staff-guests-household-${family.household?.householdId ?? 'none'}',
              ),
              title: family.household?.label ?? l10n.programsGuestsNoHousehold,
              action: switch (family.household) {
                final household? when state.canShareLinks => CatchSectionAction(
                  label: l10n.programsGuestsShareRsvpLink,
                  busy: widget.sharing.contains(household.householdId),
                  onPressed: () => widget.onShareLink(household),
                ),
                _ => null,
              },
              children: [
                if (widget.linkFailures[family.household?.householdId]
                    case final message?)
                  CatchNotice.inline(
                    tone: CatchNoticeTone.danger,
                    body: message,
                  ),
                for (final guest in family.members)
                  CatchPersonRow(
                    key: ValueKey<String>(
                      'staff-guests-guest-${guest.guestId}',
                    ),
                    name: guest.displayName,
                    support: programReplyLine(
                      l10n,
                      names: [
                        for (final function in state.functions) function.name,
                      ],
                      replies: [
                        for (final function in state.functions)
                          state.reply(guest, function),
                      ],
                    ),
                    onTap: () => widget.onEditGuest(guest),
                  ),
              ],
            ),
          ProgramGuestGroupsSection(
            groups: state.groups,
            hotels: state.hotels,
            onEditGroup: state.canManage ? widget.onEditGroup : null,
          ),
        ];
      },
    );
  }
}

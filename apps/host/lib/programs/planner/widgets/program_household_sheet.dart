import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// A household as the sheet leaves it: what `upsertProgramHousehold` takes.
@immutable
class HostProgramHouseholdDraft {
  const HostProgramHouseholdDraft({
    required this.label,
    required this.memberGuestIds,
    this.contactGuestId,
  });

  final String label;
  final List<String> memberGuestIds;

  /// Null keeps a contact the app cannot name.
  final String? contactGuestId;
}

/// The most people one household holds.
const hostProgramHouseholdLimit = 50;

/// New household, or changing one: its name, who is in it, and which of
/// them gets its link. Choosing someone from another household moves them.
/// Save returns a [HostProgramHouseholdDraft]; nothing is written here.
class HostProgramHouseholdSheet extends StatefulWidget {
  const HostProgramHouseholdSheet({
    super.key,
    required this.guests,
    required this.households,
    required this.onAddGuests,
    this.household,
    this.label = '',
    this.memberGuestIds = const [],
  });

  /// Everyone on the guest list.
  final List<ProgramGuestRow> guests;
  final List<ProgramHouseholdRow> households;

  /// Opens the page for adding guests, when there is nobody to pick.
  final VoidCallback onAddGuests;

  /// The household being changed; null for a new one.
  final ProgramHouseholdRow? household;

  /// What a new household starts with.
  final String label;
  final List<String> memberGuestIds;

  @override
  State<HostProgramHouseholdSheet> createState() =>
      _HostProgramHouseholdSheetState();
}

class _HostProgramHouseholdSheetState extends State<HostProgramHouseholdSheet> {
  late final _label = TextEditingController(
    text: widget.household?.label ?? widget.label,
  );
  late final Set<String> _members = {
    ...widget.household?.memberGuestIds ?? widget.memberGuestIds,
  };
  late String? _contact = widget.household?.contactGuestId;
  late final Set<String> _first = {..._members};
  String _query = '';

  static const _shown = 20;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  List<ProgramGuestRow> get _chosen => [
    for (final guest in widget.guests)
      if (_members.contains(guest.guestId)) guest,
  ];

  /// Who gets the link: the host's choice while they are a member. A new
  /// household, or one whose contact was taken out, falls to the first
  /// member with a phone number, or the first member.
  String? get _contactId {
    if (_members.contains(_contact)) return _contact;
    if (widget.household != null && _contact == null) return null;
    final chosen = _chosen;
    return (chosen.where((guest) => guest.phoneE164 != null).firstOrNull ??
            chosen.firstOrNull)
        ?.guestId;
  }

  void _save() => Navigator.of(context).pop(
    HostProgramHouseholdDraft(
      label: _label.text.trim(),
      memberGuestIds: [for (final guest in _chosen) guest.guestId],
      contactGuestId: _contactId,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final chosen = _chosen;
    final query = _query.trim().toLowerCase();
    final elsewhere = {
      for (final household in widget.households)
        if (household.householdId != widget.household?.householdId)
          for (final id in household.memberGuestIds) id: household.label,
    };
    // Its own people first, then those with no household, then the rest.
    int rank(ProgramGuestRow guest) => _first.contains(guest.guestId)
        ? 0
        : elsewhere.containsKey(guest.guestId)
        ? 2
        : 1;
    final matches =
        [
          for (final guest in widget.guests)
            if (query.isEmpty ||
                guest.displayName.toLowerCase().contains(query))
              guest,
        ]..sort((a, b) {
          final order = rank(a).compareTo(rank(b));
          return order != 0
              ? order
              : a.displayName.toLowerCase().compareTo(
                  b.displayName.toLowerCase(),
                );
        });
    final limit = query.isEmpty && _first.length > _shown
        ? _first.length
        : _shown;
    final contactId = _contactId;
    final people = l10n.hostProgramHouseholdPeople(count: chosen.length);
    final searchable = widget.guests.length > 8;
    return CatchSheet.standard(
      key: const ValueKey<String>('host-program-household-sheet'),
      title: widget.household == null
          ? l10n.hostProgramHouseholdNew
          : l10n.hostProgramHouseholdEdit,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-program-household-save'),
        label: l10n.programsWorkspaceFunctionSave,
        role: CatchButtonEmphasis.commit,
        onPressed: _label.text.trim().isEmpty || chosen.isEmpty ? null : _save,
      ),
      child: CatchStack(
        children: [
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchField.input(
                key: const ValueKey<String>('host-program-household-name'),
                copy: copy,
                title: l10n.hostProgramHouseholdName,
                inputHint: l10n.hostProgramHouseholdNameHint,
                contract: CatchContractConstraints
                    .upsertProgramHouseholdCallablePayloadLabel,
                controller: _label,
                textCapitalization: TextCapitalization.words,
                onChanged: (_) => setState(() {}),
              ),
              if (chosen.isNotEmpty)
                CatchField<String>.select(
                  key: const ValueKey<String>('host-program-household-contact'),
                  copy: copy,
                  title: l10n.hostProgramHouseholdContact,
                  hintText: l10n.hostProgramHouseholdContactHint,
                  contractExemption: "Picks one of the household's members.",
                  values: [for (final guest in chosen) guest.guestId],
                  value: contactId,
                  itemLabelBuilder: (id) => chosen
                      .firstWhere((guest) => guest.guestId == id)
                      .displayName,
                  onChanged: (id) => setState(() => _contact = id),
                ),
            ],
          ),
          if (searchable)
            CatchSection(
              title: people,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchSearchField(
                  key: const ValueKey<String>('host-program-household-search'),
                  copy: catchSearchFieldCopy(l10n),
                  value: _query,
                  placeholder: l10n.hostProgramHouseholdSearch,
                  contractExemption:
                      'Client-side filter over the loaded guests; never saved.',
                  onChanged: (value) => setState(() => _query = value),
                ),
              ],
            ),
          CatchSection(
            title: searchable ? null : people,
            dividers: CatchSectionPlacement.none,
            whenEmpty: widget.guests.isEmpty
                ? CatchEmptyReason.needsFirst(
                    title: l10n.emptyNewHouseholdNobodyToAddTitle,
                    action: CatchEmptyAction(
                      key: const ValueKey<String>(
                        'host-program-household-add-guests',
                      ),
                      label: l10n.hostProgramAddGuests,
                      onPressed: widget.onAddGuests,
                    ),
                  )
                : CatchEmptyReason.noMatch(
                    title: l10n.emptyNewHouseholdSearchWithNoMatchTitle,
                    clear: CatchEmptyAction(
                      key: const ValueKey<String>(
                        'host-program-household-clear',
                      ),
                      label: l10n.emptyChatsSearchWithNoMatchAction,
                      onPressed: () => setState(() => _query = ''),
                    ),
                  ),
            children: [
              for (final guest in matches.take(limit))
                CatchCheckboxInput(
                  key: ValueKey<String>(
                    'host-program-household-member-${guest.guestId}',
                  ),
                  value: _members.contains(guest.guestId),
                  label: guest.displayName,
                  description: switch (elsewhere[guest.guestId]) {
                    final label? => l10n.hostProgramHouseholdMoves(
                      household: label,
                    ),
                    null => null,
                  },
                  onChanged:
                      _members.length >= hostProgramHouseholdLimit &&
                          !_members.contains(guest.guestId)
                      ? null
                      : (value) => setState(
                          () => value
                              ? _members.add(guest.guestId)
                              : _members.remove(guest.guestId),
                        ),
                ),
              if (matches.length > limit)
                CatchText(
                  l10n.hostProgramHouseholdMore(count: matches.length - limit),
                  variant: CatchTextVariant.bodyMeta,
                  tone: CatchTextTone.secondary,
                ),
            ],
          ),
        ],
      ),
    );
  }
}

import 'dart:async';
import 'dart:math' as math;

import 'package:catch_host_app/programs/planner/widgets/program_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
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
/// [onSave] writes it while the sheet stays open.
class HostProgramHouseholdSheet extends StatefulWidget {
  const HostProgramHouseholdSheet({
    super.key,
    required this.guests,
    required this.households,
    required this.onSave,
    this.household,
    this.label = '',
    this.memberGuestIds = const [],
  });

  /// Everyone on the guest list.
  final List<ProgramGuestRow> guests;
  final List<ProgramHouseholdRow> households;

  /// The household being changed; null for a new one.
  final ProgramHouseholdRow? household;

  /// What a new household starts with.
  final String label;
  final List<String> memberGuestIds;

  /// Saves what the sheet holds, and answers null or why it failed.
  final Future<String?> Function(HostProgramHouseholdDraft draft) onSave;

  @override
  State<HostProgramHouseholdSheet> createState() =>
      _HostProgramHouseholdSheetState();
}

enum _HouseholdField { name }

final _householdLimits = <Object, CatchFieldLimits>{
  _HouseholdField.name: CatchContractConstraints
      .upsertProgramHouseholdCallablePayloadLabel
      .limits,
};

class _HostProgramHouseholdSheetState extends State<HostProgramHouseholdSheet>
    with HostProgramSheetSaving {
  late String _label = widget.household?.label ?? widget.label;
  late final Set<String> _members = {
    ...widget.household?.memberGuestIds ?? widget.memberGuestIds,
  };
  late String? _contact = widget.household?.contactGuestId;

  /// Its people who are on the guest list, before anything changes here.
  late final Set<String> _first = {for (final guest in _chosen) guest.guestId};
  String _query = '';

  static const _shown = 20;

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

  void _save() {
    final draft = HostProgramHouseholdDraft(
      label: _label.trim(),
      memberGuestIds: [for (final guest in _chosen) guest.guestId],
      contactGuestId: _contactId,
    );
    unawaited(save(draft, () => widget.onSave(draft)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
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
            if (query.isNotEmpty
                ? guest.displayName.toLowerCase().contains(query)
                // A household shows its own people until someone searches.
                : _first.isEmpty ||
                      _first.contains(guest.guestId) ||
                      _members.contains(guest.guestId))
              guest,
        ]..sort((a, b) {
          final order = rank(a).compareTo(rank(b));
          return order != 0
              ? order
              : a.displayName.toLowerCase().compareTo(
                  b.displayName.toLowerCase(),
                );
        });
    final limit = query.isEmpty && _first.isNotEmpty ? matches.length : _shown;
    final shown = math.min(matches.length, limit);
    final more =
        (query.isEmpty ? widget.guests.length : matches.length) - shown;
    final contactId = _contactId;
    return CatchFormScope(
      limits: _householdLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-program-household-name'),
                field: _HouseholdField.name,
                label: l10n.hostProgramHouseholdName,
                example: l10n.hostProgramHouseholdNameHint,
                mode: CatchTextFieldMode.name,
                value: _label,
                onChanged: (value) => setState(() => _label = value),
              ),
              if (chosen.isNotEmpty)
                CatchChoiceField<String>(
                  key: const ValueKey<String>('host-program-household-contact'),
                  label: l10n.hostProgramHouseholdContact,
                  placeholder: l10n.hostProgramHouseholdContactHint,
                  value: contactId,
                  options: [
                    for (final guest in chosen)
                      CatchSelectionMenuItem(
                        value: guest.guestId,
                        label: guest.displayName,
                      ),
                  ],
                  onChanged: (id) => setState(() => _contact = id),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostProgramHouseholdPeople(count: chosen.length),
            footer: more > 0
                ? CatchText(
                    l10n.hostProgramHouseholdMore(count: more),
                    variant: CatchTextVariant.bodyMeta,
                    tone: CatchTextTone.secondary,
                  )
                : null,
            children: [
              if (widget.guests.length > 8 || more > 0 || query.isNotEmpty)
                CatchSearchField(
                  key: const ValueKey<String>('host-program-household-search'),
                  value: _query,
                  placeholder: l10n.hostProgramHouseholdSearch,
                  contractExemption:
                      'Client-side filter over the loaded guests; never saved.',
                  onChanged: (value) => setState(() => _query = value),
                ),
              if (matches.isEmpty)
                CatchText(
                  l10n.hostProgramHouseholdNoMatch,
                  tone: CatchTextTone.secondary,
                ),
              for (final guest in matches.take(limit))
                CatchPersonRow.pick(
                  key: ValueKey<String>(
                    'host-program-household-member-${guest.guestId}',
                  ),
                  name: guest.displayName,
                  support: switch (elsewhere[guest.guestId]) {
                    final label? => l10n.hostProgramHouseholdMoves(
                      household: label,
                    ),
                    null => null,
                  },
                  selected: _members.contains(guest.guestId),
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
            ],
          ),
        ],
        key: const ValueKey<String>('host-program-household-sheet'),
        title: widget.household == null
            ? l10n.hostProgramHouseholdNew
            : l10n.hostProgramHouseholdEdit,
        error: saveError,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-program-household-save'),
          label: l10n.programsWorkspaceFunctionSave,
          loading: saving,
          onPressed: _label.trim().isEmpty || chosen.isEmpty ? null : _save,
        ),
      ),
    );
  }
}

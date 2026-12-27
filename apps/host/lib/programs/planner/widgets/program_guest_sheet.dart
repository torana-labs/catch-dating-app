import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// A guest's details as the sheet leaves them: what `upsertProgramGuest`
/// takes.
@immutable
class HostProgramGuestDraft {
  const HostProgramGuestDraft({
    required this.displayName,
    this.householdId,
    this.groupIds = const <String>[],
    this.phoneE164,
    this.email,
  });

  final String displayName;
  final String? householdId;
  final List<String> groupIds;
  final String? phoneE164;
  final String? email;

  /// Whether anything here differs from [guest].
  bool changes(ProgramGuestRow guest) =>
      displayName != guest.displayName ||
      phoneE164 != guest.phoneE164 ||
      email != guest.email ||
      householdId != guest.householdId ||
      !setEquals(groupIds.toSet(), guest.groupIds.toSet());
}

/// Changing a guest: their name, phone and email, then the household and
/// groups they belong to. Only the name is needed. Save returns a
/// [HostProgramGuestDraft]; nothing is written here.
class HostProgramGuestSheet extends StatefulWidget {
  const HostProgramGuestSheet({
    super.key,
    required this.guest,
    required this.households,
    required this.groups,
  });

  final ProgramGuestRow guest;
  final List<ProgramHouseholdRow> households;
  final List<ProgramGuestGroupRow> groups;

  @override
  State<HostProgramGuestSheet> createState() => _HostProgramGuestSheetState();
}

class _HostProgramGuestSheetState extends State<HostProgramGuestSheet> {
  late final _name = TextEditingController(text: widget.guest.displayName);
  late final _phone = TextEditingController(text: widget.guest.phoneE164);
  late final _email = TextEditingController(text: widget.guest.email);
  late String? _householdId = widget.guest.householdId;
  late final Set<String> _groupIds = {...widget.guest.groupIds};

  static final _e164 = RegExp(r'^\+[1-9][0-9]{6,14}$');

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _email.dispose();
    super.dispose();
  }

  /// The number without the spaces and dashes people type.
  String get _number => _phone.text.replaceAll(RegExp(r'[\s().-]'), '');
  bool get _phoneReady => _number.isEmpty || _e164.hasMatch(_number);

  void _save() {
    final phone = _number;
    final email = _email.text.trim();
    Navigator.of(context).pop(
      HostProgramGuestDraft(
        displayName: _name.text.trim(),
        householdId: _householdId,
        groupIds: _groupIds.toList()..sort(),
        phoneE164: phone.isEmpty ? null : phone,
        email: email.isEmpty ? null : email,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    return CatchSheet.standard(
      key: const ValueKey<String>('host-programme-guest-sheet'),
      title: l10n.hostProgramGuestEdit,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-programme-guest-save'),
        label: l10n.programsWorkspaceFunctionSave,
        role: CatchButtonEmphasis.commit,
        onPressed: _name.text.trim().isEmpty || !_phoneReady ? null : _save,
      ),
      child: CatchStack(
        children: [
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchField.input(
                key: const ValueKey<String>('host-programme-guest-name'),
                copy: copy,
                title: l10n.programsGuestsNameLabel,
                contract: CatchContractConstraints
                    .upsertProgramGuestCallablePayloadDisplayName,
                textCapitalization: TextCapitalization.words,
                controller: _name,
                onChanged: (_) => setState(() {}),
              ),
              CatchField.input(
                key: const ValueKey<String>('host-programme-guest-phone'),
                copy: copy,
                title: l10n.hostProgramSetupPhone,
                contract: CatchContractConstraints
                    .upsertProgramGuestCallablePayloadPhoneE164,
                keyboardType: TextInputType.phone,
                controller: _phone,
                errorText: _phoneReady ? null : l10n.hostProgramGuestPhoneHelp,
                onChanged: (_) => setState(() {}),
              ),
              CatchField.input(
                key: const ValueKey<String>('host-programme-guest-email'),
                copy: copy,
                title: l10n.programsGuestsEmailLabel,
                contract: CatchContractConstraints
                    .upsertProgramGuestCallablePayloadEmail,
                keyboardType: TextInputType.emailAddress,
                controller: _email,
              ),
              if (widget.households.isNotEmpty)
                CatchField<String>.select(
                  key: const ValueKey<String>('host-programme-guest-household'),
                  copy: copy,
                  title: l10n.programsGuestsHouseholdLabel,
                  contractExemption: "Picks one of the program's households.",
                  values: [
                    '',
                    for (final household in widget.households)
                      household.householdId,
                  ],
                  value: _householdId ?? '',
                  itemLabelBuilder: (id) =>
                      widget.households
                          .where((household) => household.householdId == id)
                          .firstOrNull
                          ?.label ??
                      l10n.programsGuestsNoHousehold,
                  onChanged: (id) => setState(
                    () => _householdId = id == null || id.isEmpty ? null : id,
                  ),
                ),
            ],
          ),
          if (widget.groups.isNotEmpty)
            CatchSection(
              title: l10n.programsGuestsGroupsTitle,
              dividers: CatchSectionPlacement.none,
              children: [
                CatchStack(
                  direction: CatchStackDirection.row,
                  gap: CatchStackGap.g6,
                  wrap: true,
                  children: [
                    for (final group in widget.groups)
                      CatchChip.choice(
                        key: ValueKey<String>(
                          'host-programme-guest-group-${group.groupId}',
                        ),
                        label: group.label,
                        selected: _groupIds.contains(group.groupId),
                        mode: CatchChipMode.multiple,
                        size: CatchChipSize.sm,
                        onPressed: () => setState(
                          () => _groupIds.contains(group.groupId)
                              ? _groupIds.remove(group.groupId)
                              : _groupIds.add(group.groupId),
                        ),
                      ),
                  ],
                ),
              ],
            ),
        ],
      ),
    );
  }
}

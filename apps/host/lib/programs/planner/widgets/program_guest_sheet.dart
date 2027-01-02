import 'dart:async';

import 'package:catch_host_app/programs/planner/widgets/program_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/whole_phone_field.dart';
import 'package:catch_platform/phone/whole_phone_number.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A guest's details as the sheet leaves them: what `upsertProgramGuest`
/// takes.
@immutable
class HostProgramGuestDraft {
  const HostProgramGuestDraft({
    required this.displayName,
    this.householdId,
    this.groupIds = const <String>[],
    this.phoneE164,
    this.backupPhoneE164,
    this.email,
  });

  final String displayName;
  final String? householdId;
  final List<String> groupIds;
  final String? phoneE164;
  final String? backupPhoneE164;
  final String? email;

  /// Whether anything here differs from [guest].
  bool changes(ProgramGuestRow guest) =>
      displayName != guest.displayName ||
      phoneE164 != guest.phoneE164 ||
      backupPhoneE164 != guest.backupPhoneE164 ||
      email != guest.email ||
      householdId != guest.householdId ||
      !setEquals(groupIds.toSet(), guest.groupIds.toSet());
}

/// Changing a guest: their name, phone, a backup phone and email, then the household and
/// groups they belong to. Only the name is needed. [onSave]
/// writes it while the sheet stays open.
class HostProgramGuestSheet extends StatefulWidget {
  const HostProgramGuestSheet({
    super.key,
    required this.guest,
    required this.households,
    required this.groups,
    required this.onSave,
  });

  final ProgramGuestRow guest;
  final List<ProgramHouseholdRow> households;
  final List<ProgramGuestGroupRow> groups;

  /// Saves what the sheet holds, and answers null or why it failed.
  final Future<String?> Function(HostProgramGuestDraft draft) onSave;

  @override
  State<HostProgramGuestSheet> createState() => _HostProgramGuestSheetState();
}

enum _GuestField { name, email }

final _guestLimits = <Object, CatchFieldLimits>{
  _GuestField.name: CatchContractConstraints
      .upsertProgramGuestCallablePayloadDisplayName
      .limits,
  _GuestField.email: CatchContractConstraints
      .upsertProgramGuestCallablePayloadEmail
      .limits
      .whenGiven,
};

class _HostProgramGuestSheetState extends State<HostProgramGuestSheet>
    with HostProgramSheetSaving {
  late String _name = widget.guest.displayName;
  late String _phone = widget.guest.phoneE164 ?? '';
  late String _backup = widget.guest.backupPhoneE164 ?? '';
  late String _email = widget.guest.email ?? '';
  late String? _householdId = widget.guest.householdId;
  late Set<String> _groupIds = {...widget.guest.groupIds};

  // A number saved before this check never blocks changing the rest.
  bool get _phoneReady =>
      (_phone == (widget.guest.phoneE164 ?? '') || emptyOrWholePhone(_phone)) &&
      (_phone.isEmpty ||
          _backup == (widget.guest.backupPhoneE164 ?? '') ||
          emptyOrWholePhone(_backup));

  void _save() {
    final email = _email.trim();
    final draft = HostProgramGuestDraft(
      displayName: _name.trim(),
      householdId: _householdId,
      groupIds: _groupIds.toList()..sort(),
      phoneE164: _phone.isEmpty ? null : _phone,
      // Kept only beside a first number, and never the same one twice.
      backupPhoneE164: _phone.isEmpty || _backup.isEmpty || _backup == _phone
          ? null
          : _backup,
      email: email.isEmpty ? null : email,
    );
    // Nothing changed, so there is nothing to send.
    if (!draft.changes(widget.guest)) {
      Navigator.of(context).pop();
      return;
    }
    unawaited(save(() => widget.onSave(draft)));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: _guestLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-programme-guest-name'),
                field: _GuestField.name,
                label: l10n.programsGuestsNameLabel,
                mode: CatchTextFieldMode.name,
                value: _name,
                onChanged: (value) => setState(() => _name = value),
              ),
              WholePhoneField(
                key: const ValueKey<String>('host-programme-guest-phone'),
                label: l10n.hostProgramSetupPhone,
                phone: widget.guest.phoneE164 ?? '',
                mayStay: true,
                optional: true,
                onChanged: (value) => setState(() => _phone = value),
              ),
              if (_phone.isNotEmpty)
                WholePhoneField(
                  key: const ValueKey<String>(
                    'host-programme-guest-backup-phone',
                  ),
                  label: l10n.hostProgramSetupBackupPhone,
                  phone: widget.guest.backupPhoneE164 ?? '',
                  mayStay: true,
                  optional: true,
                  onChanged: (value) => setState(() => _backup = value),
                ),
              CatchTextField(
                key: const ValueKey<String>('host-programme-guest-email'),
                field: _GuestField.email,
                label: l10n.programsGuestsEmailLabel,
                mode: CatchTextFieldMode.email,
                optional: true,
                value: _email,
                onChanged: (value) => setState(() => _email = value),
              ),
              if (widget.households.isNotEmpty)
                CatchChoiceField<String>(
                  key: const ValueKey<String>('host-programme-guest-household'),
                  label: l10n.programsGuestsHouseholdLabel,
                  placeholder: l10n.programsGuestsNoHousehold,
                  optional: true,
                  value: _householdId,
                  options: [
                    for (final household in widget.households)
                      CatchSelectionMenuItem(
                        value: household.householdId,
                        label: household.label,
                      ),
                  ],
                  onChanged: (id) => setState(() => _householdId = id),
                ),
              if (widget.groups.isNotEmpty)
                CatchMultiChoiceField<String>(
                  key: const ValueKey<String>('host-programme-guest-groups'),
                  label: l10n.programsGuestsGroupsTitle,
                  optional: true,
                  values: _groupIds,
                  options: [
                    for (final group in widget.groups)
                      CatchSelectionMenuItem(
                        value: group.groupId,
                        label: group.label,
                      ),
                  ],
                  onChanged: (ids) => setState(() => _groupIds = ids),
                ),
            ],
          ),
        ],
        key: const ValueKey<String>('host-programme-guest-sheet'),
        title: l10n.hostProgramGuestEdit,
        error: saveError,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-guest-save'),
          label: l10n.programsWorkspaceFunctionSave,
          loading: saving,
          onPressed: _name.trim().isEmpty || !_phoneReady ? null : _save,
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
import 'package:catch_host_app/programs/planner/widgets/program_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Who to invite: their name, phone and job.
typedef HostProgramInvite = ({
  String name,
  String phone,
  ProgramStaffDuty duty,
});

/// Invites one person to the team with one job. [onSave] sends it while the
/// sheet stays open.
class HostProgramInviteSheet extends StatefulWidget {
  const HostProgramInviteSheet({super.key, required this.onSave});

  /// Saves what the sheet holds, and answers null or why it failed.
  final Future<String?> Function(HostProgramInvite invite) onSave;

  @override
  State<HostProgramInviteSheet> createState() => _HostProgramInviteSheetState();
}

enum _InviteField { name }

final _inviteLimits = <Object, CatchFieldLimits>{
  _InviteField.name: CatchContractConstraints
      .inviteProgramStaffCallablePayloadDisplayName
      .limits,
};

class _HostProgramInviteSheetState extends State<HostProgramInviteSheet>
    with HostProgramSheetSaving {
  String _name = '';
  String _phone = '';
  ProgramStaffDuty? _duty;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final duty = _duty;
    final ready =
        duty != null &&
        _name.trim().isNotEmpty &&
        _phone.isNotEmpty &&
        programPhoneReady(_phone);
    return CatchFormScope(
      limits: _inviteLimits,
      child: CatchSheet.sections(
        [
          CatchSection(
            children: [
              CatchTextField(
                key: const ValueKey<String>('host-programme-invite-name'),
                field: _InviteField.name,
                label: l10n.hostProgramTeamName,
                mode: CatchTextFieldMode.name,
                value: _name,
                onChanged: (value) => setState(() => _name = value),
              ),
              ProgramPhoneField(
                inputKey: const ValueKey<String>('host-programme-invite-phone'),
                title: l10n.hostProgramSetupPhone,
                onChanged: (value) => setState(() => _phone = value),
              ),
              CatchChoiceField<ProgramStaffDuty>(
                label: l10n.hostProgramTeamJob,
                placeholder: l10n.hostProgramTeamJobPick,
                value: duty,
                options: [
                  for (final duty in ProgramStaffDuty.values)
                    CatchSelectionMenuItem(
                      value: duty,
                      label: programDutyLabel(l10n, duty),
                    ),
                ],
                onChanged: (value) => setState(() => _duty = value),
              ),
            ],
          ),
        ],
        title: l10n.hostProgramTeamInvite,
        error: saveError,
        primary: CatchDockAction(
          key: const ValueKey<String>('host-programme-invite-send'),
          label: l10n.hostProgramTeamInviteSend,
          loading: saving,
          onPressed: ready
              ? () {
                  final invite = (
                    name: _name.trim(),
                    phone: _phone,
                    duty: duty,
                  );
                  unawaited(save(invite, () => widget.onSave(invite)));
                }
              : null,
        ),
      ),
    );
  }
}

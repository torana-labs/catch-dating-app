import 'package:catch_host_app/programs/planner/program_phone.dart';
import 'package:catch_host_app/programs/planner/program_team_body.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Who to invite: their name, phone and job.
typedef HostProgramInvite = ({
  String name,
  String phone,
  ProgramStaffDuty duty,
});

/// Invites one person to the team with one job.
class HostProgramInviteSheet extends StatefulWidget {
  const HostProgramInviteSheet({super.key});

  @override
  State<HostProgramInviteSheet> createState() => _HostProgramInviteSheetState();
}

class _HostProgramInviteSheetState extends State<HostProgramInviteSheet> {
  String _name = '';
  String _phone = '';
  ProgramStaffDuty? _duty;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    final duty = _duty;
    final ready =
        duty != null &&
        _name.trim().isNotEmpty &&
        _phone.isNotEmpty &&
        programPhoneReady(_phone);
    return CatchSheet.standard(
      title: l10n.hostProgramTeamInvite,
      footer: CatchButton.sheet(
        key: const ValueKey<String>('host-programme-invite-send'),
        label: l10n.hostProgramTeamInviteSend,
        role: CatchButtonEmphasis.commit,
        onPressed: ready
            ? () => Navigator.of(context).pop<HostProgramInvite>((
                name: _name.trim(),
                phone: _phone,
                duty: duty,
              ))
            : null,
      ),
      child: CatchSection(
        dividers: CatchSectionPlacement.none,
        children: [
          CatchField.input(
            key: const ValueKey<String>('host-programme-invite-name'),
            copy: copy,
            title: l10n.hostProgramTeamName,
            contractExemption: 'Staff display name for inviteProgramStaff.',
            maxLength: 80,
            textCapitalization: TextCapitalization.words,
            onChanged: (value) => setState(() => _name = value),
          ),
          ProgramPhoneField(
            inputKey: const ValueKey<String>('host-programme-invite-phone'),
            title: l10n.hostProgramSetupPhone,
            onChanged: (value) => setState(() => _phone = value),
          ),
          CatchField.select(
            copy: copy,
            title: l10n.hostProgramTeamJob,
            contractExemption: 'One staff duty for inviteProgramStaff.',
            values: ProgramStaffDuty.values,
            value: duty,
            hintText: l10n.hostProgramTeamJobPick,
            itemLabelBuilder: (duty) => programDutyLabel(l10n, duty),
            onChanged: (value) => setState(() => _duty = value),
          ),
        ],
      ),
    );
  }
}

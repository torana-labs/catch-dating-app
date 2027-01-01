import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the host chose: who, which group and what they do there.
typedef HostGroupDutyInput = ({
  String phoneNumber,
  String groupId,
  AssistanceGroupDuty duty,
});

/// The sheet that puts someone in charge of a group. It pops a
/// [HostGroupDutyInput], or nothing when dismissed.
class HostGroupDutySheet extends StatefulWidget {
  const HostGroupDutySheet({
    super.key,
    required this.groups,
    required this.paceGroups,
  });

  final List<({String id, String label})> groups;

  /// Whether [groups] are pace groups, which can also have a pacer.
  final bool paceGroups;

  @override
  State<HostGroupDutySheet> createState() => _HostGroupDutySheetState();
}

class _HostGroupDutySheetState extends State<HostGroupDutySheet> {
  final _phoneController = TextEditingController();
  late String _groupId = widget.groups.first.id;
  var _duty = AssistanceGroupDuty.lead;
  var _showPhoneError = false;

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchField.input(
              copy: catchFieldCopy(l10n),
              title: l10n.hostsEventStaffPhone,
              contract: CatchContractConstraints
                  .grantEventStaffCallablePayloadPhoneNumber,
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              helperText: l10n.hostGroupDutiesPhoneHelp,
              errorText: _showPhoneError
                  ? l10n.hostsEventStaffPhoneRequired
                  : null,
            ),
            if (widget.groups.length > 1)
              CatchChoiceField<String>(
                label: l10n.hostEventRehearsalStaffGroup,
                value: _groupId,
                options: [
                  for (final group in widget.groups)
                    CatchSelectionMenuItem(value: group.id, label: group.label),
                ],
                onChanged: (id) => setState(() => _groupId = id!),
              ),
            CatchChoiceField<AssistanceGroupDuty>(
              label: l10n.hostEventRehearsalStaffDuty,
              help: assistanceGroupDutyBody(l10n, _duty),
              value: _duty,
              options: [
                for (final duty in assistanceGroupDutiesFor(
                  paceGroup: widget.paceGroups,
                ))
                  CatchSelectionMenuItem(
                    value: duty,
                    label: assistanceGroupDutyLabel(l10n, duty),
                  ),
              ],
              onChanged: (duty) => setState(() => _duty = duty!),
            ),
          ],
        ),
      ],
      title: l10n.hostGroupDutiesAdd,
      subtitle: l10n.hostGroupDutiesBody,
      primary: CatchDockAction(
        label: l10n.hostGroupDutiesSave,
        onPressed: _submit,
      ),
    );
  }

  void _submit() {
    final phone = _phoneController.text.trim();
    if (phone.length < 8) {
      setState(() => _showPhoneError = true);
      return;
    }
    Navigator.of(
      context,
    ).pop((phoneNumber: phone, groupId: _groupId, duty: _duty));
  }
}

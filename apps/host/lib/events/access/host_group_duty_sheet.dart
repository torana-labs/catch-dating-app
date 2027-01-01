import 'package:catch_host_app/events/access/staff_phone.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_staff_copy.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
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
    this.dialCode,
  });

  /// The country code to start on; null starts on the default one.
  final String? dialCode;

  final List<({String id, String label})> groups;

  /// Whether [groups] are pace groups, which can also have a pacer.
  final bool paceGroups;

  @override
  State<HostGroupDutySheet> createState() => _HostGroupDutySheetState();
}

class _HostGroupDutySheetState extends State<HostGroupDutySheet> {
  late PhoneParts _phone = (
    dialCode: widget.dialCode ?? defaultCountryMarket.dialCode,
    number: '',
  );
  late String _groupId = widget.groups.first.id;
  var _duty = AssistanceGroupDuty.lead;
  var _showPhoneError = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSheet.sections(
      [
        CatchSection(
          dividers: CatchSectionPlacement.none,
          children: [
            PhoneNumberField(
              // No contract: staffPhoneNumber checks the whole number.
              label: l10n.hostsEventStaffPhone,
              value: _phone,
              help: l10n.hostGroupDutiesPhoneHelp,
              error: _showPhoneError ? l10n.hostsEventStaffPhoneRequired : null,
              onChanged: (phone) => setState(() => _phone = phone),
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
              value: _duty,
              options: [
                for (final duty in assistanceGroupDutiesFor(
                  paceGroup: widget.paceGroups,
                ))
                  CatchSelectionMenuItem(
                    value: duty,
                    label: assistanceGroupDutyLabel(l10n, duty),
                    sublabel: assistanceGroupDutyBody(l10n, duty),
                  ),
              ],
              help: assistanceGroupDutyBody(l10n, _duty),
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
    final phone = staffPhoneNumber(_phone);
    if (phone == null) {
      setState(() => _showPhoneError = true);
      return;
    }
    Navigator.of(
      context,
    ).pop((phoneNumber: phone, groupId: _groupId, duty: _duty));
  }
}

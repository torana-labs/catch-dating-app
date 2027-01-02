import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:material_ui/material_ui.dart';

/// What the host chose in the grant sheet: a phone number and how long the
/// door access lasts.
class HostEventStaffGrantInput {
  const HostEventStaffGrantInput({
    required this.phoneNumber,
    required this.window,
  });

  final String phoneNumber;
  final HostEventStaffGrantWindow window;
}

/// The sheet that grants temporary door access, or lets a [judge] give marks:
/// a phone number (at least
/// eight characters, with the required-number error) and an access window.
/// It pops a [HostEventStaffGrantInput], or nothing when dismissed.
class HostEventStaffGrantSheet extends StatefulWidget {
  const HostEventStaffGrantSheet({super.key, this.judge = false});

  final bool judge;

  @override
  State<HostEventStaffGrantSheet> createState() =>
      _HostEventStaffGrantSheetState();
}

class _HostEventStaffGrantSheetState extends State<HostEventStaffGrantSheet> {
  final _phoneController = TextEditingController();
  var _window = HostEventStaffGrantWindow.twelveHours;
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
              errorText: _showPhoneError
                  ? l10n.hostsEventStaffPhoneRequired
                  : null,
            ),
            CatchField<HostEventStaffGrantWindow>.select(
              copy: catchFieldCopy(l10n),
              title: l10n.hostsEventStaffAccessDuration,
              contractExemption:
                  'One of the fixed access windows; the server sets the end.',
              values: HostEventStaffGrantWindow.values,
              value: _window,
              itemLabelBuilder: (window) => _windowLabel(l10n, window),
              onChanged: (window) =>
                  setState(() => _window = window ?? _window),
            ),
          ],
        ),
      ],
      title: widget.judge
          ? l10n.hostMatchesJudgeTitle
          : l10n.hostsEventStaffGrantTitle,
      subtitle: widget.judge
          ? l10n.hostMatchesJudgeSubtitle
          : l10n.hostsEventStaffGrantSubtitle,
      primary: CatchDockAction(
        label: widget.judge
            ? l10n.hostMatchesJudgeAction
            : l10n.hostsEventStaffGrantAction,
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
    ).pop(HostEventStaffGrantInput(phoneNumber: phone, window: _window));
  }
}

String _windowLabel(
  AppLocalizations l10n,
  HostEventStaffGrantWindow window,
) => switch (window) {
  HostEventStaffGrantWindow.fourHours => l10n.hostsEventStaffDurationFourHours,
  HostEventStaffGrantWindow.twelveHours =>
    l10n.hostsEventStaffDurationTwelveHours,
  HostEventStaffGrantWindow.oneDay => l10n.hostsEventStaffDurationOneDay,
  HostEventStaffGrantWindow.sevenDays => l10n.hostsEventStaffDurationSevenDays,
};

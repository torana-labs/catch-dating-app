import 'package:catch_host_app/events/access/staff_phone.dart';
import 'package:catch_kernel/country_markets.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_platform/forms/phone_number_field.dart';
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
/// a whole phone number and how long the access lasts.
/// It pops a [HostEventStaffGrantInput], or nothing when dismissed.
class HostEventStaffGrantSheet extends StatefulWidget {
  const HostEventStaffGrantSheet({
    super.key,
    this.judge = false,
    this.dialCode,
  });

  final bool judge;

  /// The country code to start on; null starts on the default one.
  final String? dialCode;

  @override
  State<HostEventStaffGrantSheet> createState() =>
      _HostEventStaffGrantSheetState();
}

class _HostEventStaffGrantSheetState extends State<HostEventStaffGrantSheet> {
  late PhoneParts _phone = (
    dialCode: widget.dialCode ?? defaultCountryMarket.dialCode,
    number: '',
  );
  var _window = HostEventStaffGrantWindow.twelveHours;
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
              error: _showPhoneError ? l10n.hostsEventStaffPhoneRequired : null,
              onChanged: (phone) => setState(() => _phone = phone),
            ),
            CatchChoiceField<HostEventStaffGrantWindow>(
              label: l10n.hostsEventStaffAccessDuration,
              value: _window,
              options: [
                for (final window in HostEventStaffGrantWindow.values)
                  CatchSelectionMenuItem(
                    value: window,
                    label: _windowLabel(l10n, window),
                  ),
              ],
              onChanged: (window) => setState(() => _window = window!),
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
    final phone = staffPhoneNumber(_phone);
    if (phone == null) {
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

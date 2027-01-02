part of 'host_operational_roster_section.dart';

enum _GuestField { name, email, places }

/// Adds one guest by hand: a name, and a phone number, an email and places
/// when the host has them. It closes with the guest to add.
class HostManualAttendeeSheet extends StatefulWidget {
  const HostManualAttendeeSheet({super.key, this.typed, this.problem});

  /// What was typed before, when that guest could not be added.
  final EventAttendeeImportRow? typed;

  /// Why that guest could not be added: the server's code, or the error.
  final Object? problem;

  @override
  State<HostManualAttendeeSheet> createState() =>
      _HostManualAttendeeSheetState();
}

class _HostManualAttendeeSheetState extends State<HostManualAttendeeSheet> {
  late var _name = widget.typed?.displayName ?? '';
  late var _email = widget.typed?.email ?? '';
  late var _phone = switch (widget.typed?.phone) {
    null => (dialCode: defaultCountryMarket.dialCode, number: ''),
    final typed =>
      splitPhoneNumber(typed) ??
          (dialCode: defaultCountryMarket.dialCode, number: typed),
  };
  late var _places = widget.typed?.partySize ?? 1;
  var _checked = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: {
        _GuestField.name: CatchContractConstraints
            .importEventAttendeesCallablePayloadRowsItemsDisplayName
            .limits,
        _GuestField.email: CatchContractConstraints
            .importEventAttendeesCallablePayloadRowsItemsEmail
            .limits,
        _GuestField.places: CatchContractConstraints
            .importEventAttendeesCallablePayloadRowsItemsPartySize
            .limits,
      },
      child: CatchSheet.sections(
        [
          CatchStack(
            children: [
              CatchTextField(
                field: _GuestField.name,
                label: l10n.hostsOperationalRosterFieldName,
                mode: CatchTextFieldMode.name,
                value: _name,
                error: _checked && _name.trim().isEmpty
                    ? l10n.hostsOperationalRosterManualNameRequired
                    : null,
                onChanged: (value) => setState(() => _name = value),
              ),
              PhoneNumberField(
                // No contract: the import reads the whole number.
                label: l10n.hostsOperationalRosterFieldPhone,
                optional: true,
                value: _phone,
                error: _checked && !emptyOrWholePhone(_wholePhone)
                    ? l10n.hostsOperationalRosterManualPhoneProblem
                    : null,
                onChanged: (value) => setState(() => _phone = value),
              ),
              CatchTextField(
                field: _GuestField.email,
                label: l10n.hostsOperationalRosterFieldEmail,
                mode: CatchTextFieldMode.email,
                optional: true,
                value: _email,
                onChanged: (value) => setState(() => _email = value),
              ),
              CatchStepperField(
                title: l10n.hostsOperationalRosterFieldPlaces,
                field: _GuestField.places,
                value: _places,
                onChanged: (value) => setState(() => _places = value),
                decreaseSemanticLabel: l10n.hostsOperationalRosterPlacesFewer,
                increaseSemanticLabel: l10n.hostsOperationalRosterPlacesMore,
              ),
            ],
          ),
        ],
        title: l10n.hostsOperationalRosterManualTitle,
        subtitle: l10n.hostsOperationalRosterManualSubtitle,
        primary: CatchDockAction(
          label: l10n.hostsOperationalRosterManualSave,
          onPressed: _submit,
        ),
        error: switch (widget.problem) {
          null => null,
          'invalid-phone' || 'shared-phone-identity' =>
            l10n.hostsOperationalRosterManualPhoneProblem,
          'invalid-email' => l10n.hostsOperationalRosterManualEmailProblem,
          String() => l10n.hostsOperationalRosterManualProblem,
          final error => appErrorMessage(
            error,
            l10n: l10n,
            context: AppErrorContext.event,
          ),
        },
      ),
    );
  }

  String get _wholePhone =>
      wholePhoneNumber(dialCode: _phone.dialCode, typed: _phone.number);

  void _submit() {
    final name = _name.trim();
    if (name.isEmpty || !emptyOrWholePhone(_wholePhone)) {
      setState(() => _checked = true);
      return;
    }
    Navigator.of(context).pop(
      EventAttendeeImportRow(
        rowId: 'manual',
        displayName: name,
        phone: _nullableText(_wholePhone),
        email: _nullableText(_email),
        partySize: _places,
        status: EventAttendeeStatus.registered,
      ),
    );
  }
}

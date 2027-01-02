part of 'host_operational_roster_section.dart';

class HostManualAttendeeSheet extends StatefulWidget {
  const HostManualAttendeeSheet({super.key, this.typed, this.problem});

  /// What was typed before, when that guest could not be added.
  final EventAttendeeImportRow? typed;

  /// The code of why that guest could not be added.
  final String? problem;

  @override
  State<HostManualAttendeeSheet> createState() =>
      _HostManualAttendeeSheetState();
}

class _HostManualAttendeeSheetState extends State<HostManualAttendeeSheet> {
  late final _nameController = TextEditingController(
    text: widget.typed?.displayName,
  );
  late final _phoneController = TextEditingController(
    text: widget.typed?.phone,
  );
  late final _emailController = TextEditingController(
    text: widget.typed?.email,
  );
  var _showNameError = false;
  late var _places = widget.typed?.partySize ?? 1;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return CatchSheet.sections(
      [
        CatchFieldLanes.divided(
          children: [
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: context.l10n.hostsOperationalRosterFieldName,
              contract: CatchContractConstraints
                  .importEventAttendeesCallablePayloadRowsItemsDisplayName,
              controller: _nameController,
              errorText: _showNameError
                  ? context.l10n.hostsOperationalRosterManualNameRequired
                  : null,
            ),
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: context.l10n.hostsOperationalRosterFieldPhone,
              contract: CatchContractConstraints
                  .importEventAttendeesCallablePayloadRowsItemsPhone,
              controller: _phoneController,
              keyboardType: TextInputType.phone,
            ),
            CatchField.input(
              copy: catchFieldCopy(context.l10n),
              title: context.l10n.hostsOperationalRosterFieldEmail,
              contract: CatchContractConstraints
                  .importEventAttendeesCallablePayloadRowsItemsEmail,
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
            ),
            CatchField.stepper(
              copy: catchFieldCopy(context.l10n),
              title: context.l10n.hostsOperationalRosterFieldPlaces,
              contract: CatchContractConstraints
                  .importEventAttendeesCallablePayloadRowsItemsPartySize,
              value: _places,
              min: 1,
              max: 20,
              onChanged: (value) => setState(() => _places = value.toInt()),
              decreaseSemanticLabel:
                  context.l10n.hostsOperationalRosterPlacesFewer,
              increaseSemanticLabel:
                  context.l10n.hostsOperationalRosterPlacesMore,
            ),
          ],
        ),
      ],
      title: context.l10n.hostsOperationalRosterManualTitle,
      subtitle: context.l10n.hostsOperationalRosterManualSubtitle,
      primary: CatchDockAction(
        label: context.l10n.hostsOperationalRosterManualSave,
        onPressed: _submit,
      ),
      error: switch (widget.problem) {
        null => null,
        'invalid-phone' || 'shared-phone-identity' =>
          context.l10n.hostsOperationalRosterManualPhoneProblem,
        'invalid-email' =>
          context.l10n.hostsOperationalRosterManualEmailProblem,
        _ => context.l10n.hostsOperationalRosterManualProblem,
      },
    );
  }

  void _submit() {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _showNameError = true);
      return;
    }
    Navigator.of(context).pop(
      EventAttendeeImportRow(
        rowId: 'manual',
        displayName: name,
        phone: _nullableText(_phoneController.text),
        email: _nullableText(_emailController.text),
        partySize: _places,
        status: EventAttendeeStatus.registered,
      ),
    );
  }
}

import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_save_failure_notice.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/forms/whole_phone_field.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _SetupField {
  hotel,
  address,
  reception,
  pickup,
  terminal,
  zone,
  instructions,
  vendor,
  contact,
}

final _setupLimits = <Object, CatchFieldLimits>{
  _SetupField.hotel:
      CatchContractConstraints.upsertProgramHotelCallablePayloadName.limits,
  _SetupField.address:
      CatchContractConstraints.upsertProgramHotelCallablePayloadAddress.limits,
  _SetupField.reception: CatchContractConstraints
      .upsertProgramHotelCallablePayloadReceptionContact
      .limits,
  _SetupField.pickup: CatchContractConstraints
      .upsertProgramPickupPointCallablePayloadLabel
      .limits,
  _SetupField.terminal: CatchContractConstraints
      .upsertProgramPickupPointCallablePayloadTerminal
      .limits,
  _SetupField.zone: CatchContractConstraints
      .upsertProgramPickupPointCallablePayloadMeetingZone
      .limits,
  _SetupField.instructions: CatchContractConstraints
      .upsertProgramPickupPointCallablePayloadInstructions
      .limits,
  _SetupField.vendor:
      CatchContractConstraints.upsertTransportVendorCallablePayloadName.limits,
  _SetupField.contact: CatchContractConstraints
      .upsertTransportVendorCallablePayloadContactName
      .limits,
};

/// A hotel, pickup point or car vendor form in board order. It keeps
/// nothing: every keystroke goes back through [onChanged].
class HostProgramSetupBody extends StatelessWidget {
  const HostProgramSetupBody({
    super.key,
    required this.kind,
    required this.draft,
    required this.revision,
    required this.onChanged,
    this.onPickPlace,
    this.vendors,
    this.error,
  });

  final HostProgramSetupKind kind;
  final HostProgramSetupDraft draft;

  /// Changes when a saved record is loaded into the form.
  final int revision;
  final ValueChanged<HostProgramSetupDraft> onChanged;

  /// Finds the hotel on the map (hotel page only).
  final VoidCallback? onPickPlace;

  /// The vendors already on the program (vendor page only); null until they
  /// are read.
  final List<ProgramVendorOption>? vendors;

  /// Why the last save did not go through.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fields = switch (kind) {
      HostProgramSetupKind.hotel => [
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-name-$revision'),
          field: _SetupField.hotel,
          label: l10n.hostProgramSetupHotel,
          value: draft.name,
          mode: CatchTextFieldMode.name,
          onChanged: (v) => onChanged(draft.copyWith(name: v)),
        ),
        CatchPickerField(
          key: const ValueKey<String>('host-programme-setup-map'),
          label: l10n.hostProgramFunctionMap,
          text: draft.pin?.address ?? draft.pin?.name,
          placeholder: l10n.hostProgramFunctionMapEmpty,
          icon: CatchIcons.map,
          onOpen: onPickPlace,
        ),
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-address-$revision'),
          field: _SetupField.address,
          label: l10n.hostProgramSetupAddress,
          value: draft.address,
          onChanged: (v) => onChanged(draft.copyWith(address: v)),
        ),
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-contact-$revision'),
          field: _SetupField.reception,
          label: l10n.hostProgramSetupReception,
          value: draft.contact,
          optional: true,
          mode: CatchTextFieldMode.dial,
          onChanged: (v) => onChanged(draft.copyWith(contact: v)),
        ),
      ],
      HostProgramSetupKind.pickup => [
        CatchChoiceField<HostProgramPickupKind>(
          key: const ValueKey<String>('host-programme-setup-kind'),
          label: l10n.hostProgramSetupKind,
          value: draft.pickupKind,
          onChanged: (value) => onChanged(draft.copyWith(pickupKind: value)),
          options: [
            for (final value in HostProgramPickupKind.values)
              CatchSelectionMenuItem(
                value: value,
                label: switch (value) {
                  HostProgramPickupKind.airport => l10n.hostProgramSetupAirport,
                  HostProgramPickupKind.railway => l10n.hostProgramSetupStation,
                  HostProgramPickupKind.venue => l10n.hostProgramSetupVenue,
                  HostProgramPickupKind.other => l10n.hostProgramSetupOther,
                },
              ),
          ],
        ),
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-name-$revision'),
          field: _SetupField.pickup,
          label: l10n.hostProgramSetupWhere,
          value: draft.name,
          mode: CatchTextFieldMode.name,
          onChanged: (v) => onChanged(draft.copyWith(name: v)),
        ),
        if (draft.pickupKind == HostProgramPickupKind.airport)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              CatchTextField(
                key: ValueKey<String>('host-programme-setup-code-$revision'),
                // No contract: HostProgramSetupDraft.codeReady checks the three letters.
                label: l10n.hostProgramSetupCode,
                value: draft.code,
                optional: true,
                mode: CatchTextFieldMode.capitals,
                error: draft.codeReady
                    ? null
                    : l10n.hostProgramSetupCodeInvalid,
                onChanged: (v) => onChanged(draft.copyWith(code: v)),
              ),
              CatchTextField(
                key: ValueKey<String>(
                  'host-programme-setup-terminal-$revision',
                ),
                field: _SetupField.terminal,
                label: l10n.hostProgramSetupTerminal,
                value: draft.terminal,
                optional: true,
                onChanged: (v) => onChanged(draft.copyWith(terminal: v)),
              ),
            ],
          ),
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-zone-$revision'),
          field: _SetupField.zone,
          label: l10n.hostProgramSetupGreeters,
          value: draft.meetingZone,
          optional: true,
          onChanged: (v) => onChanged(draft.copyWith(meetingZone: v)),
        ),
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-instructions-$revision'),
          field: _SetupField.instructions,
          label: l10n.hostProgramSetupInstructions,
          value: draft.instructions,
          optional: true,
          onChanged: (v) => onChanged(draft.copyWith(instructions: v)),
        ),
      ],
      HostProgramSetupKind.vendor => [
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-name-$revision'),
          field: _SetupField.vendor,
          label: l10n.hostProgramSetupVendor,
          value: draft.name,
          mode: CatchTextFieldMode.name,
          onChanged: (v) => onChanged(draft.copyWith(name: v)),
        ),
        CatchTextField(
          key: ValueKey<String>('host-programme-setup-contact-$revision'),
          field: _SetupField.contact,
          label: l10n.hostProgramSetupContact,
          value: draft.contact,
          optional: true,
          onChanged: (v) => onChanged(draft.copyWith(contact: v)),
        ),
        WholePhoneField(
          key: ValueKey<String>('host-programme-setup-phone-$revision'),
          label: l10n.hostProgramSetupPhone,
          optional: true,
          onChanged: (v) => onChanged(draft.copyWith(phone: v)),
        ),
      ],
    };
    return CatchFormScope(
      limits: _setupLimits,
      child: CatchPageBody.screen(
        lane: CatchPageBodySize.reading,
        children: [
          if (error case final error?) HostProgramSaveFailureNotice(error),
          CatchSection(dividers: CatchSectionPlacement.none, children: fields),
          if (vendors case final vendors?
              when kind == HostProgramSetupKind.vendor)
            CatchSection(
              title: l10n.hostProgramSetupVendors,
              empty: l10n.hostProgramSetupVendorsEmpty,
              children: [
                for (final vendor in vendors)
                  CatchFactRow(
                    key: ValueKey<String>(
                      'host-programme-vendor-${vendor.vendorId}',
                    ),
                    label: vendor.name,
                    value: vendor.boundToProgram
                        ? l10n.hostProgramSetupVendorHere
                        : null,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

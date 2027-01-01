import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _SetupField { name, address, contact, code, terminal, zone, instructions }

const _setupLimits = <Object, CatchFieldLimits>{
  _SetupField.name: CatchFieldLimits(required: true, maxLength: 140),
  _SetupField.address: CatchFieldLimits(required: true, maxLength: 300),
  _SetupField.contact: CatchFieldLimits(maxLength: 140),
  _SetupField.code: CatchFieldLimits(maxLength: 3),
  _SetupField.terminal: CatchFieldLimits(maxLength: 40),
  _SetupField.zone: CatchFieldLimits(maxLength: 140),
  _SetupField.instructions: CatchFieldLimits(maxLength: 500),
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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    CatchTextField field(
      _SetupField id,
      String label,
      String value,
      HostProgramSetupDraft Function(String) update, {
      CatchTextFieldMode mode = CatchTextFieldMode.sentence,
      bool optional = true,
      String? error,
    }) => CatchTextField(
      key: ValueKey<String>('host-programme-setup-${id.name}-$revision'),
      field: id,
      label: label,
      value: value,
      mode: mode,
      optional: optional,
      error: error,
      onChanged: (text) => onChanged(update(text)),
    );
    final fields = switch (kind) {
      HostProgramSetupKind.hotel => [
        field(
          _SetupField.name,
          l10n.hostProgramSetupHotel,
          draft.name,
          (v) => draft.copyWith(name: v),
          mode: CatchTextFieldMode.name,
          optional: false,
        ),
        CatchPickerField(
          key: const ValueKey<String>('host-programme-setup-map'),
          label: l10n.hostProgramFunctionMap,
          text: draft.pin?.address ?? draft.pin?.name,
          placeholder: l10n.hostProgramFunctionMapEmpty,
          icon: CatchIcons.map,
          onOpen: onPickPlace,
        ),
        field(
          _SetupField.address,
          l10n.hostProgramSetupAddress,
          draft.address,
          (v) => draft.copyWith(address: v),
          optional: false,
        ),
        field(
          _SetupField.contact,
          l10n.hostProgramSetupReception,
          draft.contact,
          (v) => draft.copyWith(contact: v),
          mode: CatchTextFieldMode.dial,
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
        field(
          _SetupField.name,
          l10n.hostProgramSetupWhere,
          draft.name,
          (v) => draft.copyWith(name: v),
          mode: CatchTextFieldMode.name,
          optional: false,
        ),
        if (draft.pickupKind == HostProgramPickupKind.airport)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              field(
                _SetupField.code,
                l10n.hostProgramSetupCode,
                draft.code,
                (v) => draft.copyWith(code: v),
                mode: CatchTextFieldMode.capitals,
                error: draft.codeReady
                    ? null
                    : l10n.hostProgramSetupCodeInvalid,
              ),
              field(
                _SetupField.terminal,
                l10n.hostProgramSetupTerminal,
                draft.terminal,
                (v) => draft.copyWith(terminal: v),
              ),
            ],
          ),
        field(
          _SetupField.zone,
          l10n.hostProgramSetupGreeters,
          draft.meetingZone,
          (v) => draft.copyWith(meetingZone: v),
        ),
        field(
          _SetupField.instructions,
          l10n.hostProgramSetupInstructions,
          draft.instructions,
          (v) => draft.copyWith(instructions: v),
        ),
      ],
      HostProgramSetupKind.vendor => [
        field(
          _SetupField.name,
          l10n.hostProgramSetupVendor,
          draft.name,
          (v) => draft.copyWith(name: v),
          mode: CatchTextFieldMode.name,
          optional: false,
        ),
        field(
          _SetupField.contact,
          l10n.hostProgramSetupContact,
          draft.contact,
          (v) => draft.copyWith(contact: v),
        ),
        ProgramPhoneField(
          key: ValueKey<String>('host-programme-setup-phone-$revision'),
          title: l10n.hostProgramSetupPhone,
          onChanged: (v) => onChanged(draft.copyWith(phone: v)),
        ),
      ],
    };
    return CatchFormScope(
      limits: _setupLimits,
      child: CatchPageBody.screen(
        children: [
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

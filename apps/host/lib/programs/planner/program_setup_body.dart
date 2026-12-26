import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A hotel, pickup point or car vendor form in board order. It keeps
/// nothing: every keystroke goes back through [onChanged].
class HostProgramSetupBody extends StatelessWidget {
  const HostProgramSetupBody({
    super.key,
    required this.kind,
    required this.draft,
    required this.revision,
    required this.onChanged,
    this.vendors,
  });

  final HostProgramSetupKind kind;
  final HostProgramSetupDraft draft;

  /// Changes when a saved record is loaded into the form.
  final int revision;
  final ValueChanged<HostProgramSetupDraft> onChanged;

  /// The vendors already on the program (vendor page only); null until they
  /// are read.
  final List<ProgramVendorOption>? vendors;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final copy = catchFieldCopy(l10n);
    CatchField field(
      String id,
      String title,
      String value,
      HostProgramSetupDraft Function(String) update, {
      IconData? icon,
      TextInputType? keyboardType,
      int maxLength = 140,
      String? helper,
      String? error,
    }) => CatchField.input(
      key: ValueKey<String>('host-programme-setup-$id-$revision'),
      copy: copy,
      title: title,
      contractExemption: 'Programme setup field the planner types.',
      initialValue: value,
      leading: icon == null ? null : CatchIcon(icon),
      keyboardType: keyboardType,
      maxLength: maxLength,
      helperText: helper,
      errorText: error,
      onChanged: (text) => onChanged(update(text)),
    );
    final fields = switch (kind) {
      HostProgramSetupKind.hotel => [
        field(
          'name',
          l10n.hostProgramSetupHotel,
          draft.name,
          (v) => draft.copyWith(name: v),
          icon: CatchIcons.hotel,
        ),
        field(
          'address',
          l10n.hostProgramSetupAddress,
          draft.address,
          (v) => draft.copyWith(address: v),
          maxLength: 240,
        ),
        field(
          'contact',
          l10n.hostProgramSetupReception,
          draft.contact,
          (v) => draft.copyWith(contact: v),
          keyboardType: TextInputType.phone,
        ),
      ],
      HostProgramSetupKind.pickup => [
        CatchPageTabBar<HostProgramPickupKind>.segmented(
          selected: draft.pickupKind,
          label: l10n.hostProgramSetupKind,
          onChanged: (value) => onChanged(draft.copyWith(pickupKind: value)),
          options: [
            for (final value in HostProgramPickupKind.values)
              CatchOption<HostProgramPickupKind>(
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
          'name',
          l10n.hostProgramSetupWhere,
          draft.name,
          (v) => draft.copyWith(name: v),
          icon: CatchIcons.arrivals,
        ),
        if (draft.pickupKind == HostProgramPickupKind.airport)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              field(
                'code',
                l10n.hostProgramSetupCode,
                draft.code,
                (v) => draft.copyWith(code: v),
                maxLength: 3,
                error: draft.codeReady
                    ? null
                    : l10n.hostProgramSetupCodeInvalid,
              ),
              field(
                'terminal',
                l10n.hostProgramSetupTerminal,
                draft.terminal,
                (v) => draft.copyWith(terminal: v),
                maxLength: 40,
              ),
            ],
          ),
        field(
          'zone',
          l10n.hostProgramSetupGreeters,
          draft.meetingZone,
          (v) => draft.copyWith(meetingZone: v),
        ),
        field(
          'instructions',
          l10n.hostProgramSetupInstructions,
          draft.instructions,
          (v) => draft.copyWith(instructions: v),
          maxLength: 500,
        ),
      ],
      HostProgramSetupKind.vendor => [
        field(
          'name',
          l10n.hostProgramSetupVendor,
          draft.name,
          (v) => draft.copyWith(name: v),
          icon: CatchIcons.taxi,
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: [
            field(
              'contact',
              l10n.hostProgramSetupContact,
              draft.contact,
              (v) => draft.copyWith(contact: v),
            ),
            field(
              'phone',
              l10n.hostProgramSetupPhone,
              draft.phone,
              (v) => draft.copyWith(phone: v),
              keyboardType: TextInputType.phone,
              helper: l10n.hostProgramSetupPhoneHelp,
            ),
          ],
        ),
      ],
    };
    return CatchPageBody.screen(
      children: [
        CatchSection(dividers: CatchSectionPlacement.none, children: fields),
        if (vendors case final vendors?
            when kind == HostProgramSetupKind.vendor)
          CatchSection(
            title: l10n.hostProgramSetupVendors,
            empty: l10n.hostProgramSetupVendorsEmpty,
            children: [
              for (final vendor in vendors)
                CatchIndexRow(
                  key: ValueKey<String>(
                    'host-programme-vendor-${vendor.vendorId}',
                  ),
                  icon: CatchIcons.taxi,
                  title: vendor.name,
                  end: CatchRowEnd.value(
                    vendor.boundToProgram
                        ? l10n.hostProgramSetupVendorHere
                        : null,
                  ),
                  onTap: null,
                ),
            ],
          ),
      ],
    );
  }
}

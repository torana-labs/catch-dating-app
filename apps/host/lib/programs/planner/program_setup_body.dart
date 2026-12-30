import 'package:catch_host_app/programs/planner/program_setup_state.dart';
import 'package:catch_host_app/programs/planner/widgets/program_phone_field.dart';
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
    this.onPickPlace,
    this.vendors,
    this.vendorsError,
    this.onRetryVendors,
    this.nameFocus,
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

  /// Why the vendors could not be read.
  final Object? vendorsError;
  final VoidCallback? onRetryVendors;

  /// The name field's focus, where adding the first vendor starts.
  final FocusNode? nameFocus;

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
      String? error,
      FocusNode? focusNode,
    }) => CatchField.input(
      key: ValueKey<String>('host-programme-setup-$id-$revision'),
      copy: copy,
      title: title,
      contractExemption: 'Programme setup field the planner types.',
      initialValue: value,
      leading: icon == null ? null : CatchIcon(icon),
      keyboardType: keyboardType,
      maxLength: maxLength,
      errorText: error,
      focusNode: focusNode,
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
        CatchIndexRow(
          key: const ValueKey<String>('host-programme-setup-map'),
          icon: CatchIcons.map,
          title: l10n.hostProgramFunctionMap,
          subtitle:
              draft.pin?.address ??
              draft.pin?.name ??
              l10n.hostProgramFunctionMapEmpty,
          end: const CatchRowEnd.opens(),
          onTap: onPickPlace,
        ),
        field(
          'address',
          l10n.hostProgramSetupAddress,
          draft.address,
          (v) => draft.copyWith(address: v),
          maxLength: 300,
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
          focusNode: nameFocus,
        ),
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            field(
              'contact',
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
        ),
      ],
    };
    return CatchPageBody.screen(
      children: [
        CatchSection(dividers: CatchSectionPlacement.none, children: fields),
        if (kind == HostProgramSetupKind.vendor)
          if (vendorsError != null)
            CatchSection.failed(
              key: const ValueKey<String>('host-programme-setup-vendors-error'),
              title: l10n.hostProgramSetupVendors,
              message: l10n.loadFailedVendors,
              retryLabel: l10n.sharedActionTryAgain,
              onRetry: onRetryVendors,
            )
          else if (vendors == null)
            CatchSection.loading(title: l10n.hostProgramSetupVendors)
          else
            CatchSection(
              title: l10n.hostProgramSetupVendors,
              whenEmpty: CatchEmptyReason.firstUse(
                title: l10n.emptySetupVendorsTitle,
                action: CatchEmptyAction(
                  key: const ValueKey<String>(
                    'host-programme-setup-vendor-add',
                  ),
                  label: l10n.emptySetupVendorsAction,
                  onPressed: () => nameFocus?.requestFocus(),
                ),
              ),
              children: [
                for (final vendor in vendors!)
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

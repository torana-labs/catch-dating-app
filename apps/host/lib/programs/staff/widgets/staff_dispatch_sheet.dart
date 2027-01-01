import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _Field { plate }

final _limits = <Object, CatchFieldLimits>{
  _Field.plate: CatchContractConstraints
      .dispatchProgramTripCallablePayloadPlateDisplay
      .limits
      .needed,
};

/// A choice in the dispatch sheet: a vehicle class, a vendor or a party to
/// wait for.
@immutable
class StaffDispatchChoice {
  const StaffDispatchChoice({required this.id, required this.label});

  final String id;
  final String label;
}

/// Sending a car: who goes where, the number plate, the vehicle, the vendor,
/// parties still inside to wait for, and Dispatch now.
class StaffDispatchSheet extends StatelessWidget {
  const StaffDispatchSheet({
    super.key,
    required this.vehicle,
    required this.summary,
    required this.plate,
    required this.onPlateChanged,
    required this.classes,
    required this.classId,
    required this.onClass,
    required this.vendors,
    required this.vendorId,
    required this.onVendor,
    required this.holds,
    required this.held,
    required this.onHold,
    required this.canDispatch,
    required this.busy,
    required this.onDispatch,
    required this.onClose,
    this.vendorNote,
    this.error,
  });

  /// The suggested vehicle, for the title.
  final String vehicle;

  /// Vendor, people and destination: "Lantern Lane Travels · 6 guests to the Haveli".
  final String summary;
  final String plate;
  final ValueChanged<String> onPlateChanged;
  final List<StaffDispatchChoice> classes;
  final String classId;
  final ValueChanged<String> onClass;
  final List<StaffDispatchChoice> vendors;
  final String? vendorId;
  final ValueChanged<String?> onVendor;

  /// Under the vendors while they load, or why there are none.
  final String? vendorNote;

  /// Parties bound for the same place, not out yet, the car could wait for.
  final List<StaffDispatchChoice> holds;
  final Set<String> held;
  final ValueChanged<String> onHold;
  final bool canDispatch;
  final bool busy;
  final String? error;
  final VoidCallback onDispatch;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        key: const ValueKey<String>('staff-dispatch-sheet'),
        [
          CatchSection(
            dividers: CatchSectionPlacement.none,
            children: [
              CatchTextField(
                key: const ValueKey<String>('staff-dispatch-plate'),
                label: l10n.hostStaffDispatchPlate,
                field: _Field.plate,
                example: l10n.hostStaffDispatchPlateHint,
                mode: CatchTextFieldMode.capitals,
                value: plate,
                onChanged: onPlateChanged,
              ),
              if (classes.length > 1)
                CatchChoiceField<String>(
                  key: const ValueKey<String>('staff-dispatch-vehicle'),
                  label: l10n.hostStaffDispatchVehicle,
                  value: classId,
                  options: [
                    for (final choice in classes)
                      CatchSelectionMenuItem(
                        value: choice.id,
                        label: choice.label,
                      ),
                  ],
                  onChanged: (id) {
                    if (id != null) onClass(id);
                  },
                ),
              CatchChoiceField<String>(
                key: const ValueKey<String>('staff-dispatch-vendor'),
                label: l10n.hostStaffDispatchVendor,
                help: vendorNote,
                optional: true,
                value: vendorId,
                options: [
                  for (final choice in vendors)
                    CatchSelectionMenuItem(
                      value: choice.id,
                      label: choice.label,
                    ),
                ],
                onChanged: vendors.isEmpty ? null : onVendor,
              ),
              if (holds.isNotEmpty)
                CatchControlField(
                  label: l10n.hostStaffDispatchHold,
                  child: CatchStack(
                    direction: CatchStackDirection.row,
                    wrap: true,
                    children: [
                      for (final choice in holds)
                        CatchChip.choice(
                          label: choice.label,
                          selected: held.contains(choice.id),
                          mode: CatchChipMode.multiple,
                          onPressed: () => onHold(choice.id),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        title: l10n.hostStaffDispatchSheetTitle(vehicle: vehicle),
        subtitle: summary,
        error: error,
        primary: CatchDockAction(
          key: const ValueKey<String>('staff-dispatch-now'),
          label: l10n.hostStaffDispatchNow,
          icon: CatchIcons.taxi,
          loading: busy,
          onPressed: canDispatch ? onDispatch : null,
        ),
        secondary: CatchDockAction(
          label: l10n.hostStaffClose,
          onPressed: onClose,
        ),
      ),
    );
  }
}

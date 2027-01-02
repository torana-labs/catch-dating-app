import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

enum _Field { party }

final _limits = <Object, CatchFieldLimits>{
  _Field.party: CatchContractConstraints
      .createProgramWalkInCallablePayloadPartySize
      .limits,
};

/// Everything the door can do for one guest: check in the number that came,
/// change it when more of them come later, or undo it, Did not come for a guest still expected, and
/// Record payment for a walk-in.
class StaffDoorGuestSheet extends StatefulWidget {
  const StaffDoorGuestSheet({
    super.key,
    required this.guest,
    required this.saving,
    required this.onCheckIn,
    required this.onUndo,
    required this.onNoShow,
    required this.onClose,
    this.onPayment,
    this.onWalkIn,
    this.error,
  });

  final ProgramDoorGuest guest;
  final bool saving;

  /// Checks the guest in with how many came, or changes the number of one who
  /// is in.
  final ValueChanged<int> onCheckIn;
  final VoidCallback onUndo;
  final VoidCallback onNoShow;
  final VoidCallback onClose;

  /// Records what a walk-in paid; null for an invited guest, and until the
  /// currency is known.
  final VoidCallback? onPayment;

  /// Adds them as a walk-in with how many came, where the server can't check
  /// them in; null everywhere else.
  final ValueChanged<int>? onWalkIn;
  final String? error;

  @override
  State<StaffDoorGuestSheet> createState() => _StaffDoorGuestSheetState();
}

/// What was pressed last in the sheet, which shows the wait.
enum _Press { checkIn, undo, noShow }

class _StaffDoorGuestSheetState extends State<StaffDoorGuestSheet> {
  _Press? _pressed;

  void _press(_Press press, VoidCallback run) {
    if (widget.saving) return;
    setState(() => _pressed = press);
    run();
  }

  CatchButtonStatus _statusOf(_Press press) =>
      widget.saving && _pressed == press
      ? CatchButtonStatus.loading
      : CatchButtonStatus.idle;

  /// The number chosen here; until then it follows the guest.
  int? _chosen;
  int get _party => _chosen ?? widget.guest.partySize ?? 1;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final guest = widget.guest;
    final isIn = guest.isCheckedIn;
    final onWalkIn = widget.onWalkIn;
    return CatchFormScope(
      limits: _limits,
      child: CatchSheet.sections(
        key: const ValueKey<String>('staff-door-guest-sheet'),
        [
          CatchStepperField(
            key: const ValueKey<String>('staff-door-party'),
            title: l10n.hostStaffDoorCame,
            value: _party,
            field: _Field.party,
            decreaseSemanticLabel: l10n.hostStaffDoorFewer,
            increaseSemanticLabel: l10n.hostStaffDoorMore,
            onChanged: (party) => setState(() => _chosen = party),
          ),
          CatchStack(
            children: [
              if (widget.onPayment case final pay?)
                CatchButton(
                  key: const ValueKey<String>('staff-door-payment'),
                  label: l10n.doorPaymentSave,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  onPressed: pay,
                ),
              if (onWalkIn != null)
                CatchButton(
                  key: const ValueKey<String>('staff-door-check-in'),
                  label: l10n.hostStaffDoorCheckInCount(count: _party),
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  status: _statusOf(_Press.checkIn),
                  onPressed: () =>
                      _press(_Press.checkIn, () => widget.onCheckIn(_party)),
                )
              else if (isIn)
                CatchButton(
                  key: const ValueKey<String>('staff-door-undo'),
                  label: l10n.hostStaffDoorUndoCheckIn,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  status: _statusOf(_Press.undo),
                  onPressed: () => _press(_Press.undo, widget.onUndo),
                )
              else if (guest.attendanceStatus ==
                  ProgramFunctionAttendanceStatus.expected)
                CatchButton(
                  key: const ValueKey<String>('staff-door-no-show'),
                  label: l10n.hostStaffDoorMarkNoShow,
                  variant: CatchButtonVariant.secondary,
                  fullWidth: true,
                  status: _statusOf(_Press.noShow),
                  onPressed: () => _press(_Press.noShow, widget.onNoShow),
                ),
            ],
          ),
        ],
        title: guest.displayName,
        subtitle: [
          ?guest.householdLabel,
          if (isIn)
            l10n.hostStaffDoorPartyIn(count: guest.partySize ?? 1)
          else
            l10n.hostStaffDoorPartyExpected(count: guest.partySize ?? 1),
        ].join(' · '),
        error: widget.error,
        primary: onWalkIn != null
            ? CatchDockAction(
                key: const ValueKey<String>('staff-door-as-walk-in'),
                label: l10n.hostStaffDoorAddWalkIn,
                onPressed: widget.saving ? null : () => onWalkIn(_party),
              )
            : CatchDockAction(
                key: const ValueKey<String>('staff-door-check-in'),
                label: isIn
                    ? l10n.hostProgramSave
                    : l10n.hostStaffDoorCheckInCount(count: _party),
                loading: widget.saving && _pressed == _Press.checkIn,
                onPressed: isIn && _party == (guest.partySize ?? 1)
                    ? null
                    : () => _press(
                        _Press.checkIn,
                        () => widget.onCheckIn(_party),
                      ),
              ),
        secondary: CatchDockAction(
          label: l10n.hostStaffClose,
          onPressed: widget.onClose,
        ),
      ),
    );
  }
}

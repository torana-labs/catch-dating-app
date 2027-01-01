import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/forms/contract_limits.dart';
import 'package:catch_platform/schema_contracts/generated/field_constraints.g.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What the trip sheet asks for: send it to the driver, mark it arrived, or
/// void it with a reason.
@immutable
class HostProgramTripDecision {
  const HostProgramTripDecision.arrived() : voidReason = null, share = false;
  const HostProgramTripDecision.voided(String this.voidReason) : share = false;
  const HostProgramTripDecision.share() : voidReason = null, share = true;

  final String? voidReason;

  /// Send the driver a link to the trip.
  final bool share;
}

/// One trip: who it carried, and Send to the driver, Mark arrived or Void
/// this trip.
class HostProgramTripSheet extends StatefulWidget {
  const HostProgramTripSheet({super.key, required this.trip});

  final ProgramTripSummary trip;

  @override
  State<HostProgramTripSheet> createState() => _HostProgramTripSheetState();
}

enum _TripField { reason }

final _tripLimits = <Object, CatchFieldLimits>{
  _TripField.reason:
      CatchContractConstraints.programTripActionCallablePayloadReason.limits,
};

class _HostProgramTripSheetState extends State<HostProgramTripSheet> {
  /// Taking the trip out of the counts, which needs a reason first.
  bool _voiding = false;
  String _reason = '';

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final trip = widget.trip;
    final live = trip.status == TransportTripStatus.enRoute;
    final canVoid =
        trip.status != TransportTripStatus.voided &&
        trip.status != TransportTripStatus.cancelled;
    final title =
        '${trip.vendorName ?? l10n.hostProgramTripsNoVendor} · '
        '${trip.plateDisplay}';
    if (_voiding) {
      return CatchFormScope(
        limits: _tripLimits,
        child: CatchSheet.sections(
          [
            CatchSection(
              children: [
                CatchTextField(
                  key: const ValueKey<String>('host-programme-trip-reason'),
                  field: _TripField.reason,
                  label: l10n.hostProgramTripsVoidReason,
                  autofocus: true,
                  value: _reason,
                  onChanged: (value) => setState(() => _reason = value),
                ),
              ],
            ),
          ],
          title: title,
          subtitle: trip.destinationLabel,
          primary: CatchDockAction(
            key: const ValueKey<String>('host-programme-trip-void'),
            label: l10n.hostProgramTripsVoid,
            onPressed: _reason.trim().isEmpty
                ? null
                : () => Navigator.of(
                    context,
                  ).pop(HostProgramTripDecision.voided(_reason.trim())),
          ),
          secondary: CatchDockAction(
            key: const ValueKey<String>('host-programme-trip-void-back'),
            label: l10n.hostProgramTripsVoidBack,
            onPressed: () => setState(() => _voiding = false),
          ),
        ),
      );
    }
    return CatchSheet.sections(
      [
        CatchSection(
          children: [
            CatchText(
              trip.guestNames.isEmpty
                  ? l10n.hostProgramPeople(count: trip.passengerCount)
                  : trip.guestNames.join(', '),
            ),
            if (live)
              CatchLinkRow(
                key: const ValueKey<String>('host-programme-trip-share'),
                icon: CatchIcons.share,
                title: l10n.hostProgramTripsShare,
                onTap: () => Navigator.of(
                  context,
                ).pop(const HostProgramTripDecision.share()),
              ),
          ],
        ),
      ],
      title: title,
      subtitle: trip.destinationLabel,
      primary: live
          ? CatchDockAction(
              key: const ValueKey<String>('host-programme-trip-arrived'),
              label: l10n.hostProgramTripsMarkArrived,
              onPressed: () => Navigator.of(
                context,
              ).pop(const HostProgramTripDecision.arrived()),
            )
          : null,
      secondary: canVoid
          ? CatchDockAction(
              key: const ValueKey<String>('host-programme-trip-ask-void'),
              label: l10n.hostProgramTripsVoid,
              destructive: true,
              onPressed: () => setState(() => _voiding = true),
            )
          : null,
    );
  }
}

import 'package:catch_l10n/l10n.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// A car on its way to the hotel desk: the vehicle and plate, how far out it
/// is, and each guest in it with the room the desk holds for them. Arrived
/// records the car reaching the hotel.
class StaffHotelTripCard extends StatelessWidget {
  const StaffHotelTripCard({
    super.key,
    required this.trip,
    required this.now,
    required this.rooms,
    required this.onArrived,
    this.busy = false,
    this.here = false,
    this.gone = false,
  });

  final ProgramTripSummary trip;
  final DateTime now;

  /// Room labels by guest name, from the hotel's room board; null until that
  /// has loaded.
  final Map<String, String>? rooms;

  final VoidCallback onArrived;

  /// The arrival is on its way to the server.
  final bool busy;

  /// The car has come, though the trip read last still had it on its way.
  final bool here;

  /// It is no longer among the cars on the way, and nobody here saw it come.
  final bool gone;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final eta = trip.estimatedArriveAt;
    final minutes = eta?.difference(now).inMinutes;
    final onTheWay =
        !here && !gone && trip.status == TransportTripStatus.enRoute;
    final status = switch (trip.status) {
      TransportTripStatus.enRoute when here => l10n.hostStaffHotelArrived,
      TransportTripStatus.enRoute when gone => l10n.hostStaffHotelGone,
      TransportTripStatus.enRoute => switch (minutes) {
        null => l10n.hostStaffHotelOnTheWay,
        <= 1 => l10n.hostStaffHotelAlmostHere,
        final left => l10n.hostStaffHotelMinutesAway(count: left),
      },
      TransportTripStatus.arrived => l10n.hostStaffHotelArrived,
      TransportTripStatus.cancelled ||
      TransportTripStatus.voided => l10n.hostStaffHotelCancelled,
    };
    return CatchSection(
      children: [
        CatchFactRow(
          label: trip.plateDisplay,
          value: [
            status,
            ?trip.vehicleClassLabel,
            ?trip.vendorName,
          ].join(' · '),
          action: onTheWay
              ? CatchRowEndAction(
                  label: l10n.hostStaffHotelMarkArrived,
                  busy: busy,
                  onPressed: onArrived,
                )
              : null,
        ),
        for (final name in trip.guestNames)
          CatchFactRow(
            label: name,
            value: switch (rooms?[name]) {
              final room? => l10n.hostStaffHotelRoom(room: room),
              null when rooms != null => l10n.hostProgramLodgingProvisional,
              null => null,
            },
          ),
      ],
    );
  }
}

import 'package:catch_host_app/programs/program_hotel_rooms_screen.dart';
import 'package:catch_host_app/programs/staff/staff_hotel_desk_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_hotel_trip_card.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The hotel desk: guests waiting for their keys first, the three counts, the
/// hotel's rooms, each car on the way with its guests and rooms, and parties
/// still to leave the airport.
///
/// A guest with keys and a car that came stay where they were, and new ones
/// wait behind a link, so a button never moves as it is tapped.
class StaffHotelDeskBody extends StatelessWidget {
  const StaffHotelDeskBody({
    super.key,
    required this.state,
    required this.now,
    required this.busy,
    required this.onArrived,
    required this.onGiveKeys,
    required this.onRooms,
    required this.onMoreCars,
    required this.onMoreExpected,
    required this.onUpdateGuests,
    required this.onUpdateCars,
    this.arrived = const {},
    required this.onRetry,
    this.onRoomList,
  });

  final StaffHotelDeskState state;
  final DateTime now;

  /// The trip or stay whose command is on its way.
  final Set<String> busy;
  final ValueChanged<ProgramTripSummary> onArrived;
  final ValueChanged<ProgramStay> onGiveKeys;
  final VoidCallback onRooms;
  final VoidCallback onMoreCars;
  final VoidCallback onMoreExpected;

  /// Puts the guests, or the cars, of this moment in their list.
  final VoidCallback onUpdateGuests;
  final VoidCallback onUpdateCars;

  /// The cars marked Arrived from here.
  final Set<String> arrived;
  final VoidCallback onRetry;

  /// Opens the hotel's read-only room list; null leaves the link out.
  final VoidCallback? onRoomList;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<StaffHotelDeskState>(
      data: switch (state.status) {
        StaffHotelDeskStatus.loading => const CatchData.loading(),
        StaffHotelDeskStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffHotelErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
        StaffHotelDeskStatus.content => CatchData.ready(state),
      },
      sample: StaffHotelDeskState.sample,
      sectionsBuilder: (state) {
        CatchSectionAction update(int count, VoidCallback? onPressed) =>
            CatchSectionAction(
              label: count > 0
                  ? l10n.hostStaffHotelNew(count: count)
                  : l10n.hostStaffListUpdate,
              onPressed: onPressed,
            );
        return [
          // Without the room board nobody knows who is waiting, or how many
          // rooms are free.
          if (state.checkedIn != null) ...[
            CatchSection(
              title: l10n.hostStaffHotelAtDeskTitle,
              action: update(
                state.newGuests,
                state.guestsMoved ? onUpdateGuests : null,
              ),
              empty: l10n.hostStaffHotelAtDeskEmpty,
              children: [
                // As tall as the sentence it replaces.
                if (state.atDesk.isEmpty && state.newGuests > 0)
                  CatchLinkRow(
                    title: l10n.hostStaffHotelNew(count: state.newGuests),
                    onTap: onUpdateGuests,
                  ),
                for (final stay in state.atDesk)
                  StaffHotelGuestRow(
                    key: ValueKey<String>('staff-hotel-stay-${stay.stayId}'),
                    stay: stay,
                    busy: busy.contains(stay.stayId),
                    waiting: state.guestsWaiting.contains(stay.stayId),
                    onGiveKeys: () => onGiveKeys(stay),
                  ),
              ],
            ),
          ],
          CatchSection(
            children: [
              CatchLinkRow(
                key: const ValueKey<String>('staff-hotel-rooms'),
                title: l10n.hostStaffHotelRooms,
                onTap: onRooms,
              ),
              if (onRoomList case final open?)
                CatchLinkRow(
                  key: const ValueKey<String>('staff-hotel-room-list'),
                  title: l10n.hostStaffHotelRoomList,
                  onTap: open,
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostStaffHotelHeadline(
              count: state.carsOnTheWay.length,
            ),
            empty: l10n.hostStaffHotelCarsEmpty,
            dividers: CatchSectionPlacement.spaced,
            action: update(
              state.newCars,
              state.carsMoved ? onUpdateCars : null,
            ),
            more: state.moreCars
                ? CatchSectionMore(
                    label: l10n.hostStaffHotelMore,
                    onPressed: onMoreCars,
                  )
                : null,
            children: [
              for (final trip in state.cars)
                StaffHotelTripCard(
                  key: ValueKey<String>('staff-hotel-trip-${trip.tripId}'),
                  trip: trip,
                  now: now,
                  rooms: state.rooms,
                  busy: busy.contains(trip.tripId),
                  here: arrived.contains(trip.tripId),
                  gone: !state.carsOnTheWay.contains(trip.tripId),
                  onArrived: () => onArrived(trip),
                ),
            ],
          ),
          CatchSection(
            title: l10n.hostStaffHotelStillTitle,
            empty: l10n.hostStaffHotelStillEmpty,
            more: state.moreExpected
                ? CatchSectionMore(
                    label: l10n.hostStaffHotelMore,
                    onPressed: onMoreExpected,
                  )
                : null,
            children: [
              for (final leg in state.stillToLeave)
                CatchPersonRow(
                  key: ValueKey<String>('staff-hotel-leg-${leg.legId}'),
                  name: l10n.hostStaffDispatchParty(
                    party: leg.partyLabel ?? leg.guestDisplayName,
                    count: leg.passengers,
                  ),
                  support: switch (leg.curbAt) {
                    final at? => l10n.hostStaffHotelOutAt(
                      time: AppTimeFormatters.time(at.toLocal()),
                    ),
                    null =>
                      leg.readiness == TravelLegReadiness.disrupted
                          ? l10n.hostStaffArrivalsDisrupted
                          : l10n.hostStaffArrivalsNoEstimate,
                  },
                  value: switch (state.rooms?[leg.guestDisplayName]) {
                    final room? => l10n.hostStaffHotelRoom(room: room),
                    null => null,
                  },
                ),
            ],
          ),
          if (state.checkedIn != null)
            CatchMetricSection(
              children: [
                CatchMetricTile.stat(
                  label: l10n.hostStaffHotelStatCheckedIn,
                  value: '${state.checkedIn}',
                ),
                CatchMetricTile.stat(
                  label: l10n.hostStaffHotelStatToCome,
                  value: '${state.stillToCome}',
                ),
                CatchMetricTile.stat(
                  label: l10n.hostStaffHotelStatFree,
                  value: state.roomsFree == null
                      ? l10n.hostStaffNoCount
                      : '${state.roomsFree}',
                ),
              ],
            ),
        ];
      },
    );
  }
}

/// A guest at the desk: their room, and Give keys until they have them.
class StaffHotelGuestRow extends StatelessWidget {
  const StaffHotelGuestRow({
    super.key,
    required this.stay,
    required this.busy,
    required this.waiting,
    required this.onGiveKeys,
  });

  final ProgramStay stay;
  final bool busy;

  /// Still waiting for the keys, as far as the room board knows.
  final bool waiting;
  final VoidCallback onGiveKeys;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPersonRow(
      name: stay.guestDisplayName,
      support: [
        if (stay.roomLabel case final room?)
          l10n.hostStaffHotelRoom(room: room),
        if (waiting && stay.roomReadyAt != null) l10n.hostStaffHotelRoomReady,
      ].join(' · '),
      value: waiting ? null : programStayStatusLabel(l10n, stay.status),
      action: !waiting
          ? null
          : CatchRowEndAction(
              label: l10n.hostStaffHotelGiveKeys,
              busy: busy,
              onPressed: onGiveKeys,
            ),
    );
  }
}

import 'package:catch_host_app/programs/staff/staff_hotel_desk_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_hotel_trip_card.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The hotel desk: guests waiting for their keys first, the three counts, each
/// car on the way with its guests and rooms, parties still to leave the
/// airport, and the hotel's rooms.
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
    required this.onFirstPage,
    required this.onRetry,
    this.onRoomList,
    this.error,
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
  final VoidCallback onFirstPage;
  final VoidCallback onRetry;

  /// Opens the hotel's read-only room list; null leaves the link out.
  final VoidCallback? onRoomList;

  /// The last command's failure.
  final String? error;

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
      sectionsBuilder: (state) => [
        if (error case final message?)
          CatchNotice.inline(tone: CatchNoticeTone.danger, body: message),
        // Without the room board nobody knows who is waiting, or how many
        // rooms are free.
        if (state.checkedIn != null) ...[
          CatchSection(
            title: l10n.hostStaffHotelAtDeskTitle,
            empty: l10n.hostStaffHotelAtDeskEmpty,
            children: [
              for (final stay in state.atDesk)
                CatchPersonRow(
                  key: ValueKey<String>('staff-hotel-stay-${stay.stayId}'),
                  name: stay.guestDisplayName,
                  support: [
                    if (stay.roomLabel case final room?)
                      l10n.hostStaffHotelRoom(room: room),
                    if (stay.roomReadyAt != null) l10n.hostStaffHotelRoomReady,
                  ].join(' · '),
                  action: CatchRowEndAction(
                    label: l10n.hostStaffHotelGiveKeys,
                    onPressed: busy.contains(stay.stayId)
                        ? null
                        : () => onGiveKeys(stay),
                  ),
                ),
            ],
          ),
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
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
        ],
        if (state.paged)
          CatchButton(
            label: l10n.hostStaffHotelFirstPage,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.md,
            onPressed: onFirstPage,
          ),
        CatchSection(
          title: state.onTheWay.isEmpty
              ? l10n.hostStaffHotelOnTheWayTitle
              : l10n.hostStaffHotelHeadline(count: state.onTheWay.length),
          dividers: CatchSectionPlacement.spaced,
          empty: l10n.hostStaffHotelOnTheWayEmpty,
          action: state.moreCars
              ? CatchSectionAction(
                  label: l10n.hostStaffHotelMore,
                  onPressed: onMoreCars,
                )
              : null,
          children: [
            for (final trip in state.onTheWay)
              StaffHotelTripCard(
                key: ValueKey<String>('staff-hotel-trip-${trip.tripId}'),
                trip: trip,
                now: now,
                rooms: state.rooms,
                busy: busy.contains(trip.tripId),
                onArrived: () => onArrived(trip),
              ),
          ],
        ),
        CatchSection(
          title: l10n.hostStaffHotelStillTitle,
          empty: l10n.hostStaffHotelStillEmpty,
          action: state.moreExpected
              ? CatchSectionAction(
                  label: l10n.hostStaffHotelMore,
                  onPressed: onMoreExpected,
                )
              : null,
          children: [
            for (final leg in state.stillToLeave)
              CatchIndexRow(
                key: ValueKey<String>('staff-hotel-leg-${leg.legId}'),
                title: l10n.hostStaffDispatchParty(
                  party: leg.partyLabel ?? leg.guestDisplayName,
                  count: leg.passengers,
                ),
                subtitle: switch (leg.curbAt) {
                  final at? => l10n.hostStaffHotelOutAt(
                    time: AppTimeFormatters.time(at.toLocal()),
                  ),
                  null =>
                    leg.readiness == TravelLegReadiness.disrupted
                        ? l10n.hostStaffArrivalsDisrupted
                        : l10n.hostStaffArrivalsNoEstimate,
                },
                end: CatchRowEnd.value(state.rooms[leg.guestDisplayName]),
                onTap: null,
              ),
          ],
        ),
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey<String>('staff-hotel-rooms'),
              title: l10n.hostStaffHotelRooms,
              icon: CatchIcons.key,
              onTap: onRooms,
            ),
            if (onRoomList case final open?)
              CatchLinkRow(
                key: const ValueKey<String>('staff-hotel-room-list'),
                title: l10n.hostStaffHotelRoomList,
                icon: CatchIcons.hotel,
                onTap: open,
              ),
          ],
        ),
      ],
    );
  }
}

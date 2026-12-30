import 'package:catch_host_app/programs/staff/staff_hotel_desk_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_programmes/parts/staff_hotel_trip_card.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The hotel desk in board order: how many cars are on the way, the three
/// counts, each car with its guests and rooms, guests at the desk with Give
/// keys, parties still to leave the airport, and the link to the room list.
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
    required this.onRetryRooms,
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

  /// Reads the room board again, for who is waiting at the desk.
  final VoidCallback onRetryRooms;

  /// Opens the hotel's read-only room list; null leaves the link out.
  final VoidCallback? onRoomList;

  /// The last command's failure.
  final String? error;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    switch (state.status) {
      case StaffHotelDeskStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.cards),
        );
      case StaffHotelDeskStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error ?? state.status,
            title: l10n.loadFailedArrivals,
            onRetry: onRetry,
          ),
        );
      case StaffHotelDeskStatus.content:
        break;
    }
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchText(
          l10n.hostStaffHotelHeadline(count: state.onTheWay.length),
          variant: CatchTextVariant.pageTitle,
        ),
        CatchStack(
          direction: CatchStackDirection.row,
          equal: true,
          children: [
            CatchMetricTile.stat(
              label: l10n.hostStaffHotelStatCheckedIn,
              value: state.checkedIn == null
                  ? l10n.hostStaffNoCount
                  : '${state.checkedIn}',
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
        if (error case final message?)
          CatchNotice.inline(tone: CatchNoticeTone.danger, body: message),
        if (state.paged)
          CatchButton(
            label: l10n.hostStaffHotelFirstPage,
            variant: CatchButtonVariant.quiet,
            size: CatchButtonSize.md,
            onPressed: onFirstPage,
          ),
        CatchSection(
          title: l10n.hostStaffHotelOnTheWayTitle,
          dividers: CatchSectionPlacement.spaced,
          whenEmpty: CatchEmptyReason.fillsItself(
            title: l10n.emptyHotelDeskOnTheWayTitle,
          ),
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
        // Who is waiting comes from the room board, a read of its own: until
        // it answers nobody knows, and the desk says that instead.
        if (state.checkedIn == null)
          state.roomsError == null
              ? CatchSection.loading(title: l10n.hostStaffHotelAtDeskTitle)
              : CatchSection.failed(
                  title: l10n.hostStaffHotelAtDeskTitle,
                  message: l10n.loadFailedTheDesk,
                  retryLabel: l10n.sharedActionTryAgain,
                  onRetry: onRetryRooms,
                )
        else
          CatchSection(
            title: l10n.hostStaffHotelAtDeskTitle,
            whenEmpty: CatchEmptyReason.allClear(
              title: l10n.hostApplicationsEmptyTitle,
            ),
            action: CatchSectionAction.opens(
              label: l10n.hostStaffHotelRooms,
              onPressed: onRooms,
            ),
            children: [
              for (final stay in state.atDesk)
                CatchIndexRow(
                  key: ValueKey<String>('staff-hotel-stay-${stay.stayId}'),
                  title: stay.guestDisplayName,
                  subtitle: [
                    if (stay.roomLabel case final room?)
                      l10n.hostStaffHotelRoom(room: room),
                    if (stay.roomReadyAt != null) l10n.hostStaffHotelRoomReady,
                  ].join(' · '),
                  end: CatchRowEnd.action(
                    label: l10n.hostStaffHotelGiveKeys,
                    onPressed: busy.contains(stay.stayId)
                        ? null
                        : () => onGiveKeys(stay),
                  ),
                  onTap: null,
                ),
            ],
          ),
        CatchSection(
          title: l10n.hostStaffHotelStillTitle,
          whenEmpty: CatchEmptyReason.allClear(
            title: l10n.emptyHotelDeskStillToLeaveTheAirportTitle,
          ),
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
        if (onRoomList case final open?)
          CatchSection(
            children: [
              CatchIndexRow(
                key: const ValueKey<String>('staff-hotel-room-list'),
                title: l10n.hostStaffHotelRoomList,
                icon: CatchIcons.hotel,
                end: const CatchRowEnd.opens(),
                onTap: open,
              ),
            ],
          ),
      ],
    );
  }
}

import 'package:catch_host_app/programs/staff/staff_hotel_room_list_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The hotel's room list, read only: a guest-name search, then one row per
/// allocated room with its guests, their dates and the room number.
class StaffHotelRoomListBody extends StatelessWidget {
  const StaffHotelRoomListBody({
    super.key,
    required this.state,
    required this.onSearch,
    required this.onRetry,
  });

  final StaffHotelRoomListState state;
  final ValueChanged<String> onSearch;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchDataBody<StaffHotelRoomListState>(
      data: switch (state.status) {
        StaffHotelRoomListStatus.loading => const CatchData.loading(),
        StaffHotelRoomListStatus.error => CatchData.failed(
          CatchErrorState(
            title: l10n.hostStaffHotelRoomListErrorTitle,
            message: l10n.hostStaffJobsErrorBody,
            retryLabel: l10n.hostStaffTryAgain,
            onRetry: onRetry,
          ),
        ),
        StaffHotelRoomListStatus.content when state.rooms.isEmpty =>
          CatchData.empty(
            CatchEmptyState(
              icon: CatchIcons.hotel,
              title: l10n.hostStaffHotelRoomListEmpty,
            ),
          ),
        StaffHotelRoomListStatus.content => CatchData.ready(state),
      },
      sample: StaffHotelRoomListState.sample,
      sectionsBuilder: (state) => [
        CatchSearchField(
          key: const ValueKey<String>('staff-hotel-rooms-search'),
          copy: catchSearchFieldCopy(l10n),
          value: state.query,
          placeholder: l10n.hostStaffDoorSearch,
          semanticLabel: l10n.hostStaffDoorSearchLabel,
          contractExemption:
              'Client-side filter over the loaded room list; never persisted.',
          onChanged: onSearch,
        ),
        CatchSection(
          empty: l10n.hostStaffDoorNoMatch,
          children: [
            for (final room in state.shown)
              CatchPersonRow(
                key: ValueKey<String>('staff-hotel-room-${room.inventoryId}'),
                name: room.guests.map((guest) => guest.displayName).join(', '),
                support: [
                  _dates(l10n, staffHotelRoomStay(room)),
                  if (room.roomLabel == null) room.roomType,
                ].join(' · '),
                value: switch (room.roomLabel) {
                  final label? => l10n.hostStaffHotelRoom(room: label),
                  null => l10n.hostProgramLodgingProvisional,
                },
              ),
          ],
        ),
      ],
    );
  }

  static String _dates(
    AppLocalizations l10n,
    ({DateTime arrival, DateTime departure}) stay,
  ) => l10n.hostStaffTimeRange(
    start: AppTimeFormatters.monthDay(stay.arrival),
    end: AppTimeFormatters.monthDay(stay.departure),
  );
}

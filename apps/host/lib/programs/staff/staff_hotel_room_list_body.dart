import 'package:catch_host_app/programs/staff/staff_hotel_room_list_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/l10n/catch_ui_copy.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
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
    switch (state.status) {
      case StaffHotelRoomListStatus.loading:
        return const CatchPageBody.screen(
          child: CatchSkeleton.page(CatchSkeletonBlock.rows),
        );
      case StaffHotelRoomListStatus.error:
        return CatchPageBody.screen(
          child: CatchLocalizedErrorState(
            state.error ?? state.status,
            title: l10n.loadFailedTheRooms,
            onRetry: onRetry,
          ),
        );
      case StaffHotelRoomListStatus.content:
        break;
    }
    if (state.rooms.isEmpty) {
      return CatchPageBody.screen(
        child: CatchEmptyState.because(
          CatchEmptyReason.fillsItself(
            title: l10n.emptyHotelRoomsTitle,
            message: l10n.emptyHotelRoomsBody,
          ),
          icon: CatchIcons.hotel,
        ),
      );
    }
    final shown = CatchFilled.of(state.shown);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      // Always there, so the search field keeps the keyboard as its matches
      // come and go.
      body: shown != null
          ? const SizedBox.shrink()
          : CatchEmptyState.because(
              CatchEmptyReason.noMatch(
                title: l10n.emptyProgramDoorSearchWithNoMatchTitle,
                clear: CatchEmptyAction(
                  key: const ValueKey<String>('staff-hotel-rooms-search-clear'),
                  label: l10n.emptyChatsSearchWithNoMatchAction,
                  onPressed: () => onSearch(''),
                ),
              ),
              icon: CatchIcons.search,
            ),
      children: [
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
        if (shown != null)
          CatchSection(
            children: [
              for (final room in shown)
                CatchIndexRow(
                  key: ValueKey<String>('staff-hotel-room-${room.inventoryId}'),
                  title: room.guests
                      .map((guest) => guest.displayName)
                      .join(', '),
                  subtitle: [
                    _dates(l10n, staffHotelRoomStay(room)),
                    if (room.roomLabel == null) room.roomType,
                  ].join(' · '),
                  end: CatchRowEnd.value(switch (room.roomLabel) {
                    final label? => l10n.hostStaffHotelRoom(room: label),
                    null => l10n.hostProgramLodgingProvisional,
                  }),
                  onTap: null,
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

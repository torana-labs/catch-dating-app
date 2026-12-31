import 'package:catch_host_app/programs/planner/program_controller.dart';
import 'package:catch_host_app/programs/planner/program_rooms_state.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_programmes/data/program_room_views_repository.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_rooms_controller.g.dart';

/// Rooms at [hotelId] (or the program's first hotel): the program and
/// the hotel's room board (a listener on its view).
@riverpod
HostProgramRoomsState hostProgramRoomsController(
  Ref ref,
  String programId,
  String? hotelId,
) {
  final program = ref.watch(hostProgramControllerProvider(programId));
  final hotels = program.detail?.hotels ?? const [];
  final hotel =
      hotels.where((hotel) => hotel.hotelId == hotelId).firstOrNull ??
      hotels.firstOrNull;
  if (hotel == null) {
    return HostProgramRoomsState(program: program, hotelId: null);
  }
  final rooms = catchAsyncStateFromAsyncValue(
    ref.watch(programHotelRoomsProvider(programId, hotel.hotelId)),
  );
  return HostProgramRoomsState(
    program: program,
    hotelId: hotel.hotelId,
    rooms: rooms.value,
    error: rooms.error,
  );
}

/// The reads a room-board refresh invalidates: the hotel's rooms, or the
/// program while no hotel is chosen.
List<ProviderOrFamily> hostProgramRoomsReads(
  String programId,
  String? hotelId,
) => hotelId == null
    ? hostProgramReads(programId)
    : [programHotelRoomsProvider(programId, hotelId)];

/// [hostProgramRoomsReads] read again through a container captured before an
/// `await`.
void refreshHostProgramRoomsIn(
  ProviderContainer container,
  String programId,
  String? hotelId,
) => hostProgramRoomsReads(programId, hotelId).forEach(container.invalidate);

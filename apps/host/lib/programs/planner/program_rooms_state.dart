import 'package:catch_host_app/programs/planner/program_state.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/foundation.dart';

/// Rooms at one hotel: the program (for its hotels) and the hotel's room
/// board from its `programHotelRoomViews` listener (room blocks, stays and
/// the guests still waiting for a room).
@immutable
class HostProgramRoomsState {
  const HostProgramRoomsState({
    required this.program,
    required this.hotelId,
    this.rooms,
    this.error,
  });

  final HostProgramState program;

  /// The hotel on show; null when the program has no hotel.
  final String? hotelId;
  final ProgramHotelRooms? rooms;
  final Object? error;

  HostProgramStatus get status {
    if (program.status != HostProgramStatus.ready) return program.status;
    if (hotelId == null) return HostProgramStatus.ready;
    if (rooms == null && error != null) return HostProgramStatus.error;
    if (rooms == null) return HostProgramStatus.loading;
    return HostProgramStatus.ready;
  }

  List<ProgramHotel> get hotels => program.detail?.hotels ?? const [];

  List<ProgramRoomBlock> get blocks => rooms?.roomBlocks ?? const [];

  int get held => blocks.fold(0, (sum, block) => sum + block.totalRooms);

  int get placed => blocks.fold(0, (sum, block) => sum + block.assignedCount);

  List<ProgramUnplacedGuest> get waiting => rooms?.unplacedGuests ?? const [];

  /// Waiting guests the board has a block to suggest for.
  List<ProgramUnplacedGuest> get suggested =>
      waiting.where((guest) => guest.suggestedRoomBlockId != null).toList();

  /// The live stays in [block], in room order.
  List<ProgramStay> staysIn(ProgramRoomBlock block) =>
      (rooms?.stays ?? const <ProgramStay>[])
          .where(
            (stay) =>
                stay.roomBlockId == block.roomBlockId &&
                stay.status != ProgramStayStatus.cancelled,
          )
          .toList()
        ..sort(
          (a, b) => (a.roomLabel ?? a.guestDisplayName).compareTo(
            b.roomLabel ?? b.guestDisplayName,
          ),
        );

  ProgramRoomBlock? block(String? roomBlockId) =>
      blocks.where((block) => block.roomBlockId == roomBlockId).firstOrNull;
}

/// The shape of a hotel's rooms while they load, never shown as text.
final hostProgramRoomsSample = HostProgramRoomsState(
  program: HostProgramState(
    status: HostProgramStatus.ready,
    detail: OrganizerProgramDetail(
      program: HostProgramState.sample.detail!.program,
      functions: const [],
      pickupPoints: const [],
      hotels: const [
        ProgramHotel(hotelId: '', name: CatchSkeleton.sampleLocationText),
      ],
      counts: const {},
    ),
  ),
  hotelId: '',
  rooms: ProgramHotelRooms(
    programId: '',
    hotelId: '',
    hotelName: '',
    accessExpiresAt: null,
    generatedAt: DateTime(2026),
    roomBlocks: const [],
    stays: const [],
    unplacedGuests: [
      for (var index = 0; index < 4; index++)
        ProgramUnplacedGuest(
          guestId: 'loading-$index',
          displayName: CatchSkeleton.samplePersonName,
          suggestedRoomBlockId: null,
        ),
    ],
  ),
);

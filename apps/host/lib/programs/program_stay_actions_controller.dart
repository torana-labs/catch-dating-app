import 'package:catch_programmes/data/program_work_repository.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_stay_actions_controller.g.dart';

/// Stay-lifecycle mutations for the hotel room board: assignment, block,
/// room label, status, and the desk's room-ready / guest-arrived marks.
/// Widgets go through this controller rather than reaching into
/// repository providers directly.
@riverpod
class ProgramStayActions extends _$ProgramStayActions {
  @override
  void build() {}

  Future<ProgramMutationResult> saveStay({
    required String programId,
    required String guestId,
    required String hotelId,
    String? stayId,
    int? expectedRevision,
    String? roomBlockId,
    String? roomLabel,
    ProgramStayStatus? status,
  }) => ref
      .read(programWorkRepositoryProvider)
      .upsertStay(
        programId: programId,
        guestId: guestId,
        hotelId: hotelId,
        stayId: stayId,
        expectedRevision: expectedRevision,
        roomBlockId: roomBlockId,
        roomLabel: roomLabel,
        status: status,
      );

  /// Adds rooms held at a hotel, or changes [block].
  Future<ProgramMutationResult> saveRoomBlock({
    required String programId,
    required String hotelId,
    required ProgramRoomBlock? block,
    required String label,
    required String roomType,
    required int totalRooms,
    required int maxOccupantsPerRoom,
    required DateTime startsAt,
    required DateTime endsAt,
    required List<String> heldForGroupIds,
  }) => ref
      .read(programWorkRepositoryProvider)
      .upsertRoomBlock(
        programId: programId,
        hotelId: hotelId,
        block: block,
        label: label,
        roomType: roomType.isEmpty ? null : roomType,
        totalRooms: totalRooms,
        maxOccupantsPerRoom: maxOccupantsPerRoom,
        startsAt: startsAt,
        endsAt: endsAt,
        heldForGroupIds: heldForGroupIds,
      );

  Future<ProgramMutationResult> markStay({
    required String programId,
    required String guestId,
    required String hotelId,
    required String stayId,
    required int expectedRevision,
    bool markRoomReady = false,
    bool markHotelArrived = false,
  }) => ref
      .read(programWorkRepositoryProvider)
      .upsertStay(
        programId: programId,
        guestId: guestId,
        hotelId: hotelId,
        stayId: stayId,
        expectedRevision: expectedRevision,
        markRoomReady: markRoomReady ? true : null,
        markHotelArrived: markHotelArrived ? true : null,
      );
}

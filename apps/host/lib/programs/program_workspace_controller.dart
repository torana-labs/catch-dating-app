import 'package:catch_programmes/data/program_setup_repository.dart';
import 'package:catch_programmes/data/program_travel_party_repository.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_workspace_controller.g.dart';

/// Organizer workspace mutations for the program screens. Widgets go through
/// this controller rather than reaching into repository providers directly.
@riverpod
class ProgramWorkspaceController extends _$ProgramWorkspaceController {
  @override
  void build() {}

  ProgramSetupRepository get _repository =>
      ref.read(programSetupRepositoryProvider);

  Future<ProgramMutationResult> upsertFunction({
    required String programId,
    required String name,
    required DateTime startsAt,
    required DateTime endsAt,
    required String venueName,
    String? functionId,
    int? expectedRevision,
    String? venueNotes,
    String? status,
    ProgramFunctionDetails? details,
  }) => _repository.upsertFunction(
    programId: programId,
    name: name,
    startsAt: startsAt,
    endsAt: endsAt,
    venueName: venueName,
    functionId: functionId,
    expectedRevision: expectedRevision,
    venueNotes: venueNotes,
    status: status,
    details: details,
  );

  Future<ProgramMutationResult> upsertPickupPoint({
    required String programId,
    required String kind,
    required String label,
    String? pickupPointId,
    int? expectedRevision,
    String? iataCode,
    String? terminal,
    String? meetingZone,
    String? instructions,
    bool? active,
  }) => _repository.upsertPickupPoint(
    programId: programId,
    kind: kind,
    label: label,
    pickupPointId: pickupPointId,
    expectedRevision: expectedRevision,
    iataCode: iataCode,
    terminal: terminal,
    meetingZone: meetingZone,
    instructions: instructions,
    active: active,
  );

  Future<ProgramMutationResult> updateProgramSettings({
    required String programId,
    required int expectedRevision,
    String? title,
    ({DateTime first, DateTime last, String timezone})? days,
    ({DateTime? day, String timezone})? replyBy,
    Map<String, Object?>? transportSettings,
  }) => _repository.updateProgramSettings(
    programId: programId,
    expectedRevision: expectedRevision,
    title: title,
    days: days,
    replyBy: replyBy,
    transportSettings: transportSettings,
  );

  Future<ProgramMutationResult> upsertHotel({
    required String programId,
    required String name,
    String? hotelId,
    int? expectedRevision,
    String? address,
    double? latitude,
    double? longitude,
    String? receptionContact,
    String? notes,
    bool? active,
  }) => _repository.upsertHotel(
    programId: programId,
    name: name,
    hotelId: hotelId,
    expectedRevision: expectedRevision,
    address: address,
    latitude: latitude,
    longitude: longitude,
    receptionContact: receptionContact,
    notes: notes,
    active: active,
  );

  Future<ProgramMutationResult> applyFunctionInvitations({
    required String programId,
    required String functionId,
    required String invitationMode,
    required int expectedRevision,
    List<String>? selectedGuestIds,
  }) => _repository.applyFunctionInvitations(
    programId: programId,
    functionId: functionId,
    invitationMode: invitationMode,
    expectedRevision: expectedRevision,
    selectedGuestIds: selectedGuestIds,
  );

  Future<ProgramMutationResult> recordFunctionRsvp({
    required String programId,
    required String functionId,
    required String guestId,
    required String rsvpStatus,
    int? partySize,
    bool allowUninvited = false,
  }) => _repository.recordFunctionRsvp(
    programId: programId,
    functionId: functionId,
    guestId: guestId,
    rsvpStatus: rsvpStatus,
    partySize: partySize,
    allowUninvited: allowUninvited,
  );

  Future<ProgramMutationResult> updateGuest({
    required String programId,
    required ProgramGuestRow guest,
    required String displayName,
    required String? phoneE164,
    required String? backupPhoneE164,
    required String? email,
    required String? householdId,
    required List<String> groupIds,
  }) => _repository.updateGuest(
    programId: programId,
    guest: guest,
    displayName: displayName,
    phoneE164: phoneE164,
    backupPhoneE164: backupPhoneE164,
    email: email,
    householdId: householdId,
    groupIds: groupIds,
  );

  Future<ProgramMutationResult> upsertHousehold({
    required String programId,
    required String label,
    required List<String> memberGuestIds,
    String? contactGuestId,
    String? householdId,
    int? expectedRevision,
  }) => _repository.upsertHousehold(
    programId: programId,
    label: label,
    memberGuestIds: memberGuestIds,
    contactGuestId: contactGuestId,
    householdId: householdId,
    expectedRevision: expectedRevision,
  );

  Future<ProgramMutationResult> upsertGuestGroup({
    required String programId,
    required String label,
    required String dimension,
    String? groupId,
    int? expectedRevision,
    int? sortOrder,
    String? hotelId,
    bool clearHotel = false,
  }) => _repository.upsertGuestGroup(
    programId: programId,
    label: label,
    dimension: dimension,
    groupId: groupId,
    expectedRevision: expectedRevision,
    sortOrder: sortOrder,
    hotelId: hotelId,
    clearHotel: clearHotel,
  );

  Future<ProgramMutationResult> deleteGuestGroup({
    required String programId,
    required String groupId,
    required int expectedRevision,
  }) => _repository.deleteGuestGroup(
    programId: programId,
    groupId: groupId,
    expectedRevision: expectedRevision,
  );

  Future<ProgramMutationResult> inviteStaff({
    required String programId,
    required String phoneNumber,
    required String displayName,
    required List<ProgramDutyAssignment> duties,
    required DateTime expiresAt,
  }) => _repository.inviteStaff(
    programId: programId,
    phoneNumber: phoneNumber,
    displayName: displayName,
    duties: duties,
    expiresAt: expiresAt,
  );

  /// Cancels an invite nobody has accepted yet.
  Future<ProgramMutationResult> cancelStaffInvite({
    required String programId,
    required String inviteId,
  }) => _repository.revokeStaffInvite(programId: programId, inviteId: inviteId);

  Future<ProgramMutationResult> revokeStaff({
    required String programId,
    required ProgramStaffMember member,
  }) => _repository.revokeStaff(programId: programId, member: member);

  Future<ProgramMutationResult> archiveProgram({
    required String programId,
    required int expectedRevision,
  }) => _repository.archiveProgram(
    programId: programId,
    expectedRevision: expectedRevision,
  );

  /// Restores an archived program while its grace period lasts.
  Future<ProgramMutationResult> unarchiveProgram({
    required String programId,
    required int expectedRevision,
  }) => _repository.unarchiveProgram(
    programId: programId,
    expectedRevision: expectedRevision,
  );

  Future<({String token, DateTime expiresAt})> issueHouseholdRsvpLink({
    required String programId,
    required String householdId,
  }) => _repository.issueHouseholdRsvpLink(
    programId: programId,
    householdId: householdId,
  );

  /// Adds one guest's flight or other way in.
  Future<ProgramMutationResult> addArrival({
    required String programId,
    required String guestId,
    required String? flightNumber,
    required DateTime? scheduledArrivalAt,
    required bool international,
    required String? pickupPointId,
    required String? destinationHotelId,
    required String? destinationLabel,
    required int passengers,
    required int luggageUnits,
  }) => _repository.upsertTravelLeg(
    programId: programId,
    guestId: guestId,
    kind: 'inbound',
    flightNumber: flightNumber,
    scheduledArrivalAt: scheduledArrivalAt,
    international: international,
    pickupPointId: pickupPointId,
    destinationHotelId: destinationHotelId,
    destinationLabel: destinationLabel,
    passengers: passengers,
    luggageUnits: luggageUnits,
  );

  Future<ProgramMutationResult> updateArrival({
    required String programId,
    required ArrivalsRosterRow journey,
    required String? flightNumber,
    required DateTime? scheduledArrivalAt,
    required bool international,
    required String? pickupPointId,
    required String? destinationHotelId,
    required String? destinationLabel,
    required int passengers,
    required int luggageUnits,
  }) => _repository.updateArrival(
    programId: programId,
    journey: journey,
    flightNumber: flightNumber,
    scheduledArrivalAt: scheduledArrivalAt,
    international: international,
    pickupPointId: pickupPointId,
    destinationHotelId: destinationHotelId,
    destinationLabel: destinationLabel,
    passengers: passengers,
    luggageUnits: luggageUnits,
  );

  /// Adds how one guest leaves the hotel [hotelId]. The server keeps the
  /// flight's time and the hotel in the fields an arrival uses.
  Future<ProgramMutationResult> addDeparture({
    required String programId,
    required String guestId,
    required String? flightNumber,
    required DateTime? flightAt,
    required String? pickupPointId,
    required String hotelId,
    required int passengers,
    required int luggageUnits,
  }) => _repository.upsertTravelLeg(
    programId: programId,
    guestId: guestId,
    kind: 'outbound',
    flightNumber: flightNumber,
    scheduledArrivalAt: flightAt,
    pickupPointId: pickupPointId,
    destinationHotelId: hotelId,
    passengers: passengers,
    luggageUnits: luggageUnits,
  );

  Future<ProgramMutationResult> updateDeparture({
    required String programId,
    required ProgramDepartureRow departure,
    required String? flightNumber,
    required DateTime? flightAt,
    required String? pickupPointId,
    required String hotelId,
    required int passengers,
    required int luggageUnits,
  }) => _repository.updateDeparture(
    programId: programId,
    departure: departure,
    flightNumber: flightNumber,
    flightAt: flightAt,
    pickupPointId: pickupPointId,
    hotelId: hotelId,
    passengers: passengers,
    luggageUnits: luggageUnits,
  );

  /// Takes the guest on the journey [legId] out of the car party they ride
  /// with.
  Future<void> leaveCar({
    required String programId,
    required String legId,
    required int revision,
  }) => ref
      .read(programTravelPartyRepositoryProvider)
      .detachLeg(
        programId: programId,
        legId: legId,
        expectedRevision: revision,
      );

  /// Keeps the journeys [legIds] in one car.
  Future<ProgramMutationResult> rideTogether({
    required String programId,
    required List<String> legIds,
  }) => _repository.rideTogether(programId: programId, legIds: legIds);

  Future<ProgramManifestImportResult> importManifest({
    required String programId,
    required String mode,
    required String clientOperationId,
    required List<Map<String, Object?>> rows,
  }) => _repository.importManifest(
    programId: programId,
    mode: mode,
    clientOperationId: clientOperationId,
    rows: rows,
  );
}

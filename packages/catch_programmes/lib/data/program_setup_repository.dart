import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/backend_error_util.dart';
import 'package:catch_platform/firebase/firebase_providers.dart';
import 'package:catch_platform/schema_contracts/generated/callable_request_dtos.g.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_programmes/data/program_guest_directory_repository.dart';
import 'package:catch_programmes/domain/organizer_program_views.dart';
import 'package:catch_programmes/domain/program_calendar.dart';
import 'package:catch_programmes/domain/program_departures_models.dart';
import 'package:catch_programmes/domain/program_guest_difference.dart';
import 'package:catch_programmes/domain/program_models.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'program_setup_repository.g.dart';

/// Manager-facing program surface: program CRUD, staff grants and the
/// manifest/resources used by the arrivals workspace.
class ProgramSetupRepository {
  const ProgramSetupRepository(this._functions);

  final FirebaseFunctions _functions;

  /// `archiveProgram`: starts the 60-day anonymization grace window; the
  /// program keeps reading but every mutation surface rejects writes.
  Future<ProgramMutationResult> archiveProgram({
    required String programId,
    required int expectedRevision,
  }) => _call(
    name: 'archiveProgram',
    payload: ArchiveProgramCallableRequest(
      programId: programId,
      expectedRevision: expectedRevision,
    ).toJson(),
    action: 'archive the program',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// `unarchiveProgram`: restores the pre-archive status while the grace
  /// window is still open.
  Future<ProgramMutationResult> unarchiveProgram({
    required String programId,
    required int expectedRevision,
  }) => _call(
    name: 'unarchiveProgram',
    payload: UnarchiveProgramCallableRequest(
      programId: programId,
      expectedRevision: expectedRevision,
    ).toJson(),
    action: 'unarchive the program',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// `issueProgramHouseholdRsvpLink`: mints the guest-facing token; the
  /// client composes `${publicSiteUrl}/rsvp/<token>` for sharing.
  Future<({String token, DateTime expiresAt})> issueHouseholdRsvpLink({
    required String programId,
    required String householdId,
  }) => _call(
    name: 'issueProgramHouseholdRsvpLink',
    payload: IssueProgramHouseholdRsvpLinkCallableRequest(
      programId: programId,
      householdId: householdId,
    ).toJson(),
    action: 'create the RSVP link',
    parse: (value) {
      final map = requiredMap(value, 'household RSVP link');
      return (
        token: requiredString(map, 'token'),
        expiresAt: requiredDateTime(map, 'expiresAtMillis'),
      );
    },
  );

  /// Changes what is given of the program's name, days, time zone, reply-by
  /// date and transport settings. The days travel with the time zone they are
  /// in; a [replyBy] with no day removes the date.
  Future<ProgramMutationResult> updateProgramSettings({
    required String programId,
    required int expectedRevision,
    String? title,
    ({DateTime first, DateTime last, String timezone})? days,
    ({DateTime? day, String timezone})? replyBy,
    Map<String, Object?>? transportSettings,
  }) => _call(
    name: 'updateOrganizerProgram',
    payload: {
      ...UpdateOrganizerProgramCallableRequest(
        programId: programId,
        expectedRevision: expectedRevision,
        title: title,
        timezone: days?.timezone,
        startsAtMillis: days == null
            ? null
            : programCalendarDateInstant(
                days.first,
                days.timezone,
              ).millisecondsSinceEpoch,
        endsAtMillis: days == null
            ? null
            : programLastDayEnd(
                days.last,
                days.timezone,
              ).millisecondsSinceEpoch,
        transportSettings: transportSettings,
      ).toJson(),
      if (replyBy != null)
        'rsvpDeadlineAtMillis': switch (replyBy.day) {
          final day? => programLastDayEnd(
            day,
            replyBy.timezone,
          ).millisecondsSinceEpoch,
          null => null,
        },
    },
    action: 'update the program',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Invites bind a phone number to duties before the staff member has an
  /// account; claim-by-verified-phone materializes the grant.
  Future<ProgramMutationResult> inviteStaff({
    required String programId,
    required String phoneNumber,
    required String displayName,
    required List<ProgramDutyAssignment> duties,
    required DateTime expiresAt,
  }) => _call(
    name: 'inviteProgramStaff',
    payload: InviteProgramStaffCallableRequest(
      programId: programId,
      phoneNumber: phoneNumber,
      displayName: displayName,
      duties: duties
          .map(
            (duty) => {
              'duty': duty.duty.name,
              'pickupPointIds': duty.pickupPointIds.toList()..sort(),
              'hotelIds': duty.hotelIds.toList()..sort(),
            },
          )
          .toList(growable: false),
      expiresAtMillis: expiresAt.millisecondsSinceEpoch,
    ).toJson(),
    action: 'invite program staff',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Cancels a staff invite nobody has accepted yet.
  Future<ProgramMutationResult> revokeStaffInvite({
    required String programId,
    required String inviteId,
  }) => _call(
    name: 'revokeProgramStaffInvite',
    payload: RevokeProgramStaffInviteCallableRequest(
      programId: programId,
      inviteId: inviteId,
    ).toJson(),
    action: 'revoke the staff invite',
    parse: ProgramMutationResult.fromCallableData,
  );

  Future<ProgramMutationResult> revokeStaff({
    required String programId,
    required ProgramStaffMember member,
  }) => _call(
    name: 'revokeProgramStaff',
    payload: RevokeProgramStaffCallableRequest(
      programId: programId,
      uid: member.uid,
      expectedRevision: member.revision,
    ).toJson(),
    action: 'revoke program staff access',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// `getOrganizerProgram`: program settings, functions, pickup points,
  /// hotels and rollup counts for the manager workspace.
  Future<OrganizerProgramDetail> getProgram(String programId) => _call(
    name: 'getOrganizerProgram',
    payload: ProgramIdCallableRequest(programId: programId).toJson(),
    action: 'load the program',
    parse: OrganizerProgramDetail.fromCallableData,
  );

  /// `listProgramGuestGroups`: every group in the program, including those
  /// with no members, in the server's order (dimension, sort order, label).
  /// The server returns the whole inventory in one response (capped at 500),
  /// so there is no page to follow.
  Future<List<ProgramGuestGroupRow>> listGuestGroups(String programId) => _call(
    name: 'listProgramGuestGroups',
    payload: ProgramIdCallableRequest(programId: programId).toJson(),
    action: 'load program groups',
    parse: (value) {
      final map = requiredMap(value, 'program groups');
      return mapList(
        map['groups'],
        'groups',
      ).map(ProgramGuestGroupRow.fromMap).toList(growable: false);
    },
  );

  /// `listProgramHouseholds`: every household in the program, including
  /// those with no members, in label order (the server returns them
  /// unordered, in one response capped at 500).
  Future<List<ProgramHouseholdRow>> listHouseholds(String programId) => _call(
    name: 'listProgramHouseholds',
    payload: ProgramIdCallableRequest(programId: programId).toJson(),
    action: 'load program households',
    parse: (value) {
      final map = requiredMap(value, 'program households');
      final households = mapList(
        map['households'],
        'households',
      ).map(ProgramHouseholdRow.fromMap).toList();
      households.sort((a, b) {
        final byLabel = a.label.compareTo(b.label);
        return byLabel != 0 ? byLabel : a.householdId.compareTo(b.householdId);
      });
      return List.unmodifiable(households);
    },
  );

  /// Without [details] the stored ones stay as they are.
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
  }) => _call(
    name: 'upsertProgramFunction',
    payload: {
      ...UpsertProgramFunctionCallableRequest(
        programId: programId,
        functionId: functionId,
        expectedRevision: expectedRevision,
        name: name,
        startsAtMillis: startsAt.millisecondsSinceEpoch,
        endsAtMillis: endsAt.millisecondsSinceEpoch,
        venueName: venueName,
        venueNotes: venueNotes,
        status: status,
      ).toJson(),
      // Kept as nulls, which clear what was stored.
      ...?details?.toMap(),
    },
    action: 'save the function',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Applies the function invitation mode; `selectedGuestIds` only matters
  /// when the mode is `selectedGuests`.
  Future<ProgramMutationResult> applyFunctionInvitations({
    required String programId,
    required String functionId,
    required String invitationMode,
    required int expectedRevision,
    List<String>? selectedGuestIds,
  }) => _call(
    name: 'applyProgramFunctionInvitations',
    payload: ApplyProgramFunctionInvitationsCallableRequest(
      programId: programId,
      functionId: functionId,
      invitationMode: invitationMode,
      selectedGuestIds: selectedGuestIds,
      expectedRevision: expectedRevision,
    ).toJson(),
    action: 'update invitations',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Organizer-side RSVP correction on the household×function grid.
  Future<ProgramMutationResult> recordFunctionRsvp({
    required String programId,
    required String functionId,
    required String guestId,
    required String rsvpStatus,
    int? partySize,
    String? responseNote,
    bool allowUninvited = false,
  }) => _call(
    name: 'recordProgramFunctionRsvp',
    payload: RecordProgramFunctionRsvpCallableRequest(
      programId: programId,
      functionId: functionId,
      guestId: guestId,
      rsvpStatus: rsvpStatus,
      partySize: partySize,
      responseNote: responseNote,
      allowUninvited: allowUninvited,
    ).toJson(),
    action: 'record the RSVP',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Adds or changes a household. [contactGuestId] names the member its
  /// link goes to; leaving it out keeps an existing household's contact. A
  /// member of another household moves here, and one left out of
  /// [memberGuestIds] stays on the guest list with no household.
  Future<ProgramMutationResult> upsertHousehold({
    required String programId,
    required String label,
    required List<String> memberGuestIds,
    String? contactGuestId,
    String? householdId,
    int? expectedRevision,
  }) => _call(
    name: 'upsertProgramHousehold',
    payload: UpsertProgramHouseholdCallableRequest(
      programId: programId,
      householdId: householdId,
      expectedRevision: expectedRevision,
      label: label,
      primaryContactGuestId: contactGuestId,
      memberGuestIds: memberGuestIds,
    ).toJson(),
    action: 'save the household',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// `hotelId` pins the group to a `programHotels` doc (feeds
  /// distance-aware moment lead times). Omitted preserves the link; pass
  /// `clearHotel: true` to send the explicit null that clears it — the
  /// generated request's null-aware `toJson` cannot emit it otherwise.
  Future<ProgramMutationResult> upsertGuestGroup({
    required String programId,
    required String label,
    required String dimension,
    String? groupId,
    int? expectedRevision,
    int? sortOrder,
    String? hotelId,
    bool clearHotel = false,
  }) {
    final payload = UpsertProgramGuestGroupCallableRequest(
      programId: programId,
      groupId: groupId,
      expectedRevision: expectedRevision,
      label: label,
      dimension: dimension,
      sortOrder: sortOrder,
      hotelId: hotelId,
    ).toJson();
    if (clearHotel) {
      payload['hotelId'] = null;
    }
    return _call(
      name: 'upsertProgramGuestGroup',
      payload: payload,
      action: 'save the group',
      parse: ProgramMutationResult.fromCallableData,
    );
  }

  Future<ProgramMutationResult> deleteGuestGroup({
    required String programId,
    required String groupId,
    required int expectedRevision,
  }) => _call(
    name: 'deleteProgramGuestGroup',
    payload: DeleteProgramGuestGroupCallableRequest(
      programId: programId,
      groupId: groupId,
      expectedRevision: expectedRevision,
    ).toJson(),
    action: 'delete the group',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// `importProgramManifest`: `preview` returns counts and row errors without
  /// writing; `commit` applies. `clientOperationId` makes retries idempotent.
  Future<ProgramManifestImportResult> importManifest({
    required String programId,
    required String mode,
    required String clientOperationId,
    required List<Map<String, Object?>> rows,
  }) => _importManifestWithCallable(
    callable: 'importProgramManifest',
    programId: programId,
    mode: mode,
    clientOperationId: clientOperationId,
    rows: rows,
  );

  /// The phone picker uses a separately gated server entry point. Both
  /// endpoints share the canonical manifest schema and authority checks.
  Future<ProgramManifestImportResult> importWeddingPhoneContacts({
    required String programId,
    required String mode,
    required String clientOperationId,
    required List<Map<String, Object?>> rows,
  }) => _importManifestWithCallable(
    callable: 'importWeddingPhoneContacts',
    programId: programId,
    mode: mode,
    clientOperationId: clientOperationId,
    rows: rows,
  );

  Future<ProgramManifestImportResult> _importManifestWithCallable({
    required String callable,
    required String programId,
    required String mode,
    required String clientOperationId,
    required List<Map<String, Object?>> rows,
  }) => _call(
    name: callable,
    payload: ImportProgramManifestCallableRequest(
      programId: programId,
      mode: mode,
      clientOperationId: clientOperationId,
      rows: rows,
    ).toJson(),
    action: mode == 'commit' ? 'import the manifest' : 'preview the import',
    parse: ProgramManifestImportResult.fromCallableData,
  );

  /// Changes the details of [guest] that differ from it, and no others: an
  /// answer already given stays, and an emptied phone, email or household is
  /// cleared. It names no revision, because every answer moves the guest's
  /// on, and one given meanwhile must not refuse a new phone number.
  Future<ProgramMutationResult> updateGuest({
    required String programId,
    required ProgramGuestRow guest,
    required String displayName,
    required String? phoneE164,
    required String? backupPhoneE164,
    required String? email,
    required String? householdId,
    required List<String> groupIds,
  }) => _call(
    name: 'upsertProgramGuest',
    payload: {
      'programId': programId,
      'guestId': guest.guestId,
      if (displayName != guest.displayName) 'displayName': displayName,
      if (phoneE164 != guest.phoneE164) 'phoneE164': phoneE164,
      if (backupPhoneE164 != guest.backupPhoneE164)
        'backupPhoneE164': backupPhoneE164,
      if (email != guest.email) 'email': email,
      if (householdId != guest.householdId) 'householdId': householdId,
      if (!setEquals(groupIds.toSet(), guest.groupIds.toSet()))
        'groupIds': groupIds,
    },
    action: 'save the guest',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Guests a later guest list described differently.
  Future<ProgramGuestDifferences> listGuestDifferences(String programId) =>
      _call(
        name: 'listProgramGuestDifferences',
        payload: {'programId': programId},
        action: 'list guests with different details',
        parse: ProgramGuestDifferences.fromCallableData,
      );

  /// Saves which value is right for every detail of [guest] that differs.
  /// They go together: saving a name alone would settle it without asking.
  Future<ProgramMutationResult> settleGuestDifference({
    required String programId,
    required ProgramGuestDifference guest,
    required Map<ProgramGuestField, ProgramGuestFieldOption> choices,
  }) => _call(
    name: 'upsertProgramGuest',
    payload: UpsertProgramGuestCallableRequest(
      programId: programId,
      guestId: guest.guestId,
      expectedRevision: guest.revision,
      displayName:
          choices[ProgramGuestField.displayName]?.value ?? guest.displayName,
      fieldChoices: {
        for (final field in guest.fields.keys)
          field.name: choices[field]!.assertionId,
      },
    ).toJson(),
    action: 'settle the guest details',
    parse: ProgramMutationResult.fromCallableData,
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
  }) => _call(
    name: 'upsertProgramPickupPoint',
    payload: UpsertProgramPickupPointCallableRequest(
      programId: programId,
      pickupPointId: pickupPointId,
      expectedRevision: expectedRevision,
      kind: kind,
      label: label,
      iataCode: iataCode,
      terminal: terminal,
      meetingZone: meetingZone,
      instructions: instructions,
      active: active,
    ).toJson(),
    action: 'save the pickup point',
    parse: ProgramMutationResult.fromCallableData,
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
  }) => _call(
    name: 'upsertProgramHotel',
    payload: UpsertProgramHotelCallableRequest(
      programId: programId,
      hotelId: hotelId,
      expectedRevision: expectedRevision,
      name: name,
      address: address ?? '',
      latitude: latitude,
      longitude: longitude,
      receptionContact: receptionContact,
      notes: notes,
      active: active,
    ).toJson(),
    action: 'save the hotel',
    parse: ProgramMutationResult.fromCallableData,
  );

  Future<ProgramMutationResult> upsertVendor({
    required String organizerId,
    required String name,
    String? vendorId,
    int? expectedRevision,
    String? contactName,
    String? phoneE164,
    List<String>? programIds,
    bool? active,
  }) => _call(
    name: 'upsertTransportVendor',
    payload: UpsertTransportVendorCallableRequest(
      organizerId: organizerId,
      vendorId: vendorId,
      expectedRevision: expectedRevision,
      name: name,
      contactName: contactName,
      phoneE164: phoneE164,
      programIds: programIds,
      active: active,
    ).toJson(),
    action: 'save the vendor',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Adds a guest's travel leg.
  Future<ProgramMutationResult> upsertTravelLeg({
    required String programId,
    required String guestId,
    required String kind,
    String? flightNumber,
    String? carrierCode,
    String? originIata,
    String? destinationIata,
    DateTime? scheduledArrivalAt,
    bool? international,
    String? pickupPointId,
    String? destinationHotelId,
    String? destinationLabel,
    int passengers = 1,
    int luggageUnits = 0,
    List<String> requiredCapabilities = const [],
    bool dedicatedVehicle = false,
  }) => _call(
    name: 'upsertProgramTravelLeg',
    payload: UpsertProgramTravelLegCallableRequest(
      programId: programId,
      guestId: guestId,
      kind: kind,
      flightNumber: flightNumber,
      carrierCode: carrierCode,
      originIata: originIata,
      destinationIata: destinationIata,
      scheduledArrivalAtMillis: scheduledArrivalAt?.millisecondsSinceEpoch,
      international: international,
      pickupPointId: pickupPointId,
      destinationHotelId: destinationHotelId,
      destinationLabel: destinationLabel,
      passengers: passengers,
      luggageUnits: luggageUnits,
      requiredCapabilities: requiredCapabilities,
      dedicatedVehicle: dedicatedVehicle,
    ).toJson(),
    action: 'save the travel leg',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Changes the details of the inbound [journey] that differ from it, and no
  /// others; an emptied flight, time or pickup point is cleared. The server
  /// refuses it when the journey has changed since the planner opened it.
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
  }) => _call(
    name: 'upsertProgramTravelLeg',
    payload: {
      'programId': programId,
      'legId': journey.legId,
      'expectedRevision': journey.revision,
      'guestId': journey.guestId,
      'kind': 'inbound',
      if (flightNumber != journey.flightNumber) 'flightNumber': flightNumber,
      if (scheduledArrivalAt != journey.scheduledArrivalAt)
        'scheduledArrivalAtMillis': scheduledArrivalAt?.millisecondsSinceEpoch,
      if (international != (journey.international ?? false))
        'international': international,
      if (pickupPointId != journey.pickupPointId)
        'pickupPointId': pickupPointId,
      if (destinationHotelId != journey.destinationHotelId ||
          (destinationHotelId == null &&
              destinationLabel != journey.destinationLabel)) ...{
        'destinationHotelId': destinationHotelId,
        'destinationLabel': destinationLabel,
      },
      'passengers': passengers,
      'luggageUnits': luggageUnits,
      'requiredCapabilities': [
        for (final capability in journey.requiredCapabilities) capability.name,
      ],
      'dedicatedVehicle': journey.dedicatedVehicle,
    },
    action: 'save the travel leg',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Changes the details of the outbound [departure] that differ from it, and
  /// no others, as [updateArrival] does.
  Future<ProgramMutationResult> updateDeparture({
    required String programId,
    required ProgramDepartureRow departure,
    required String? flightNumber,
    required DateTime? flightAt,
    required String? pickupPointId,
    required String hotelId,
    required int passengers,
    required int luggageUnits,
  }) => _call(
    name: 'upsertProgramTravelLeg',
    payload: {
      'programId': programId,
      'legId': departure.legId,
      'expectedRevision': departure.revision,
      'guestId': departure.guestId,
      'kind': 'outbound',
      if (flightNumber != departure.flightNumber) 'flightNumber': flightNumber,
      if (flightAt != departure.flightAt)
        'scheduledArrivalAtMillis': flightAt?.millisecondsSinceEpoch,
      if (pickupPointId != departure.pickupPointId)
        'pickupPointId': pickupPointId,
      if (hotelId != departure.hotelId) 'destinationHotelId': hotelId,
      'passengers': passengers,
      'luggageUnits': luggageUnits,
      'requiredCapabilities': [
        for (final capability in departure.requiredCapabilities)
          capability.name,
      ],
      'dedicatedVehicle': departure.dedicatedVehicle,
    },
    action: 'save the departure',
    parse: ProgramMutationResult.fromCallableData,
  );

  /// Keeps the journeys [legIds] in one car.
  Future<ProgramMutationResult> rideTogether({
    required String programId,
    required List<String> legIds,
  }) => _call(
    name: 'upsertProgramTravelParty',
    payload: UpsertProgramTravelPartyCallableRequest(
      programId: programId,
      dedicatedVehicle: false,
      legIds: legIds,
    ).toJson(),
    action: 'keep the guests in one car',
    parse: ProgramMutationResult.fromCallableData,
  );

  Future<T> _call<T>({
    required String name,
    required Map<String, Object?> payload,
    required String action,
    required T Function(Object?) parse,
  }) => withBackendErrorContext(
    () async {
      final result = await _functions
          .httpsCallable(name)
          .call<Object?>(payload);
      return parse(result.data);
    },
    context: BackendErrorContext(
      service: BackendService.functions,
      action: action,
      resource: name,
    ),
  );
}

@riverpod
ProgramSetupRepository programSetupRepository(Ref ref) =>
    ProgramSetupRepository(ref.watch(firebaseFunctionsProvider));

/// The organiser's programs, live from `organizerProgramViews` (#1339).
@riverpod
Future<List<OrganizerProgramSummary>> organizerProgramList(
  Ref ref,
  String organizerId,
) => ref.watch(organizerProgramSummariesStreamProvider(organizerId).future);

/// One program's settings, schedule and setup lists live from
/// `organizerProgramViews` (#1339), with the guest, household, journey and
/// staff counts the server rolls up. Without the counts (offline, or the
/// callable failing) the program still shows, with none.
@riverpod
Future<OrganizerProgramDetail> organizerProgramDetail(
  Ref ref,
  String programId,
) async {
  final view = await ref.watch(
    organizerProgramViewStreamProvider(programId).future,
  );
  Map<String, int> counts;
  try {
    counts =
        (await ref.read(programSetupRepositoryProvider).getProgram(programId))
            .counts;
  } on AppException {
    counts = const {};
  }
  return organizerProgramDetailFromView(view, counts);
}

/// The program's guests with their households, function rows and groups,
/// from the trigger-kept guest directory (#2306) rather than the
/// `listProgramGuests` callable. It follows the live rows, so a guest or RSVP
/// write shows once its trigger rewrites the row.
@riverpod
Future<ProgramGuestListPage> programGuestList(Ref ref, String programId) =>
    ref.watch(programGuestDirectoryStreamProvider(programId).future);

/// Every guest group in the program, empty ones included, for the guest
/// editor's picker and the groups section. Coordinator-only on the server
/// (`programCoordinator` or manager), like the group writes.
@riverpod
Future<List<ProgramGuestGroupRow>> programGuestGroupList(
  Ref ref,
  String programId,
) => ref.watch(programSetupRepositoryProvider).listGuestGroups(programId);

/// Every household in the program, empty ones included, for the guest
/// editor's picker. The first guest page only names households with a member
/// on that page.
@riverpod
Future<List<ProgramHouseholdRow>> programHouseholdList(
  Ref ref,
  String programId,
) => ref.watch(programSetupRepositoryProvider).listHouseholds(programId);

/// The guests a later guest list described differently, read when the
/// import page opens and again after a list is added or one is settled.
@riverpod
Future<ProgramGuestDifferences> programGuestDifferences(
  Ref ref,
  String programId,
) {
  ref.providesTags({ProgramGuestDifferencesTag(programId)});
  return ref
      .watch(programSetupRepositoryProvider)
      .listGuestDifferences(programId);
}

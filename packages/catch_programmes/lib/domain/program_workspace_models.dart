part of 'program_models.dart';

/// Manager-side workspace models for the organizer program surface. Every
/// class parses only the fields the scoped callable actually returns; the
/// generated contracts remain the source of truth.

/// One row of the organizer's program list, with the lifecycle fields the
/// archive action needs (`revision` fences the mutation).
class OrganizerProgramListRow {
  const OrganizerProgramListRow({
    required this.programId,
    required this.title,
    required this.kind,
    required this.status,
    required this.timezone,
    required this.revision,
    this.startsAt,
    this.endsAt,
    this.functionCount,
    this.guestCount,
    this.flyingInCount,
    this.repliedShare,
    this.billedMinor,
    this.canArchive = false,
    this.canUnarchive = false,
    this.archivedAt,
    this.anonymizeAt,
    this.anonymizedAt,
    this.brandColor = ProgramBrandColor.rani,
    this.functions = const <OrganizerFunctionDetail>[],
  });

  factory OrganizerProgramListRow.fromMap(Map<Object?, Object?> map) {
    final timezone = requiredString(map, 'timezone');
    return OrganizerProgramListRow(
      programId: requiredString(map, 'programId'),
      title: requiredString(map, 'title'),
      kind: requiredString(map, 'kind'),
      status: requiredString(map, 'status'),
      timezone: timezone,
      revision: requiredInt(map, 'revision'),
      canArchive: map['canArchive'] == true,
      canUnarchive: map['canUnarchive'] == true,
      startsAt: programCalendarDateAtInstant(
        requiredDateTime(map, 'startsAtMillis'),
        timezone,
      ),
      endsAt: programCalendarDateAtInstant(
        requiredDateTime(map, 'endsAtMillis'),
        timezone,
      ),
      functionCount: map['functionCount'] is num
          ? (map['functionCount']! as num).toInt()
          : null,
      guestCount: (map['guestCount'] as num?)?.toInt(),
      flyingInCount: (map['flyingInCount'] as num?)?.toInt(),
      repliedShare: (map['repliedShare'] as num?)?.toDouble(),
      billedMinor: (map['billedMinor'] as num?)?.toInt(),
      archivedAt: map['archivedAtMillis'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (map['archivedAtMillis']! as num).toInt(),
            )
          : null,
      anonymizeAt: map['anonymizeAtMillis'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (map['anonymizeAtMillis']! as num).toInt(),
            )
          : null,
      anonymizedAt: map['anonymizedAtMillis'] is num
          ? DateTime.fromMillisecondsSinceEpoch(
              (map['anonymizedAtMillis']! as num).toInt(),
            )
          : null,
      brandColor: ProgramBranding.fromMap(map['branding']).color,
      functions: [
        if (map['functions'] case final List<Object?> functions)
          for (final function in functions)
            OrganizerFunctionDetail.fromMap(requiredMap(function, 'function')),
      ],
    );
  }

  final String programId;
  final String title;
  final String kind;
  final String status;
  final String timezone;
  final int revision;
  final DateTime? startsAt;
  final DateTime? endsAt;
  final int? functionCount;

  /// Planner overview numbers; null when the server could not count them.
  final int? guestCount;
  final int? flyingInCount;

  /// The share of guests who replied, 0 to 1.
  final double? repliedShare;
  final int? billedMinor;

  /// Actor-specific authority from the inventory response. Legacy responses
  /// fail closed; organizer membership and a grace deadline grant no authority.
  final bool canArchive;
  final bool canUnarchive;
  final DateTime? archivedAt;
  final DateTime? anonymizeAt;
  final DateTime? anonymizedAt;

  /// The colour the planner picked; rani until they pick one.
  final ProgramBrandColor brandColor;

  /// The program's functions as its view lists them, cancelled ones too.
  final List<OrganizerFunctionDetail> functions;

  bool get isArchived => status == 'archived';

  /// Whether the program's last day is before [now]'s day.
  bool isOver(DateTime now) =>
      endsAt?.isBefore(DateTime(now.year, now.month, now.day)) ?? false;

  /// Whether the program can still be restored at [now].
  bool canUnarchiveAt(DateTime now) =>
      canUnarchive &&
      isArchived &&
      anonymizedAt == null &&
      (anonymizeAt == null || anonymizeAt!.isAfter(now));
}

class OrganizerProgramSummary {
  const OrganizerProgramSummary({
    required this.programId,
    required this.title,
    required this.kind,
    required this.status,
    required this.revision,
    this.archivedAt,
    this.anonymizeAt,
    this.anonymizedAt,
  });

  final String programId;
  final String title;
  final ProgramKind kind;
  final ProgramStatus status;
  final int revision;
  final DateTime? archivedAt;
  final DateTime? anonymizeAt;
  final DateTime? anonymizedAt;
}

/// Whether a host said this program's guests agreed to hear from them on
/// WhatsApp.
class ProgramWhatsappConfirmation {
  const ProgramWhatsappConfirmation({required this.required, this.confirmedAt});

  /// Reads the stored answer; a program the server has not asked about, or an
  /// older server, holds nothing back.
  factory ProgramWhatsappConfirmation.fromMap(Object? value) => switch (value) {
    {'required': final bool required} => ProgramWhatsappConfirmation(
      required: required,
      confirmedAt: nullableDateTime(value['confirmedAtMillis']),
    ),
    _ => notAsked,
  };

  static const notAsked = ProgramWhatsappConfirmation(required: false);

  /// Messages to guests who have not answered wait for a host.
  final bool required;
  final DateTime? confirmedAt;

  /// Whether the host still has to answer.
  bool get asks => required && confirmedAt == null;
}

class OrganizerProgramSettings {
  const OrganizerProgramSettings({
    required this.programId,
    required this.organizerId,
    required this.kind,
    required this.title,
    required this.timezone,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.capabilities,
    required this.revision,
    this.replyBy,
    this.transportSettings,
    this.branding = ProgramBranding.standard,
    this.whatsapp = ProgramWhatsappConfirmation.notAsked,
  });

  final String programId;
  final String organizerId;
  final ProgramKind kind;
  final String title;
  final String timezone;
  final ProgramStatus status;
  final DateTime startsAt;
  final DateTime endsAt;

  /// When guests are asked to reply by; null when no date is set. Later
  /// replies still count.
  final DateTime? replyBy;
  final List<String> capabilities;
  final Map<String, Object?>? transportSettings;
  final int revision;

  /// How guest pages look; the standard look when none is stored.
  final ProgramBranding branding;
  final ProgramWhatsappConfirmation whatsapp;

  /// Whether the host still has to answer, and still can.
  bool get asksWhatsapp => whatsapp.asks && status != ProgramStatus.archived;
}

/// Where a function's venue is on the map.
class ProgramVenuePin {
  const ProgramVenuePin({
    required this.name,
    required this.latitude,
    required this.longitude,
    this.address,
    this.placeId,
  });

  /// Null when [value] is missing or isn't a pin.
  static ProgramVenuePin? tryParse(Object? value) => switch (value) {
    {
      'name': final String name,
      'latitude': final num latitude,
      'longitude': final num longitude,
    } =>
      ProgramVenuePin(
        name: name,
        latitude: latitude.toDouble(),
        longitude: longitude.toDouble(),
        address: value['address'] as String?,
        placeId: value['placeId'] as String?,
      ),
    _ => null,
  };

  final String name;
  final double latitude;
  final double longitude;
  final String? address;
  final String? placeId;

  Map<String, Object?> toMap() => {
    'name': name,
    'latitude': latitude,
    'longitude': longitude,
    'address': ?address,
    'placeId': ?placeId,
  };
}

/// What a function's form edits besides its name, venue and times. Saving
/// these replaces them all, so an empty one clears what was stored.
class ProgramFunctionDetails {
  const ProgramFunctionDetails({
    this.venuePin,
    this.dressCode,
    this.instructions,
    this.checkInEnabled = true,
  });

  final ProgramVenuePin? venuePin;
  final String? dressCode;
  final String? instructions;
  final bool checkInEnabled;

  Map<String, Object?> toMap() => {
    'venueLocation': venuePin?.toMap(),
    'dressCode': dressCode,
    'instructions': instructions,
    'checkInEnabled': checkInEnabled,
  };
}

class OrganizerFunctionDetail {
  const OrganizerFunctionDetail({
    required this.functionId,
    required this.name,
    required this.startsAt,
    required this.endsAt,
    required this.venueName,
    required this.status,
    required this.invitationMode,
    required this.checkInEnabled,
    required this.revision,
    this.venuePin,
    this.dressCode,
    this.instructions,
    this.expectedCount,
    this.checkedInCount,
  });

  factory OrganizerFunctionDetail.fromMap(Map<Object?, Object?> map) =>
      OrganizerFunctionDetail(
        functionId: requiredString(map, 'functionId'),
        name: requiredString(map, 'name'),
        startsAt: requiredDateTime(map, 'startsAtMillis'),
        endsAt: requiredDateTime(map, 'endsAtMillis'),
        venueName: requiredString(map, 'venueName'),
        status: ProgramFunctionStatus.values.byName(
          requiredString(map, 'status'),
        ),
        invitationMode: requiredString(map, 'invitationMode'),
        checkInEnabled: map['checkInEnabled'] == true,
        venuePin: ProgramVenuePin.tryParse(map['venueLocation']),
        dressCode: map['dressCode'] as String?,
        instructions: map['instructions'] as String?,
        expectedCount: map['expectedCount'] is num
            ? (map['expectedCount']! as num).toInt()
            : null,
        checkedInCount: map['checkedInCount'] is num
            ? (map['checkedInCount']! as num).toInt()
            : null,
        revision: requiredInt(map, 'revision'),
      );

  final String functionId;
  final String name;
  final DateTime startsAt;
  final DateTime endsAt;
  final String venueName;
  final ProgramFunctionStatus status;
  final String invitationMode;
  final bool checkInEnabled;
  final ProgramVenuePin? venuePin;
  final String? dressCode;
  final String? instructions;
  final int? expectedCount;
  final int? checkedInCount;
  final int revision;

  bool get isSelectedGuests => invitationMode == 'selectedGuests';
}

/// `getOrganizerProgram`: settings, functions, resources and counts.
class OrganizerProgramDetail {
  const OrganizerProgramDetail({
    required this.program,
    required this.functions,
    required this.pickupPoints,
    required this.hotels,
    required this.counts,
  });

  factory OrganizerProgramDetail.fromCallableData(Object? value) {
    final map = requiredMap(value, 'organizer program');
    final programMap = requiredMap(map['program'], 'program');
    final countsMap = requiredMap(map['counts'], 'counts');
    return OrganizerProgramDetail(
      program: OrganizerProgramSettings(
        programId: requiredString(programMap, 'programId'),
        organizerId: requiredString(programMap, 'organizerId'),
        kind: ProgramKind.values.byName(requiredString(programMap, 'kind')),
        title: requiredString(programMap, 'title'),
        timezone: requiredString(programMap, 'timezone'),
        status: ProgramStatus.values.byName(
          requiredString(programMap, 'status'),
        ),
        startsAt: requiredDateTime(programMap, 'startsAtMillis'),
        endsAt: requiredDateTime(programMap, 'endsAtMillis'),
        replyBy: nullableDateTime(programMap['rsvpDeadlineAtMillis']),
        capabilities: stringList(programMap['capabilities']),
        transportSettings:
            programMap['transportSettings'] as Map<String, Object?>?,
        revision: requiredInt(programMap, 'revision'),
        branding: ProgramBranding.fromMap(programMap['branding']),
        whatsapp: ProgramWhatsappConfirmation.fromMap(
          programMap['whatsappConfirmation'],
        ),
      ),
      functions: mapList(
        map['functions'],
        'functions',
      ).map(OrganizerFunctionDetail.fromMap).toList(growable: false),
      pickupPoints: mapList(
        map['pickupPoints'],
        'pickupPoints',
      ).map(ProgramStation.fromMap).toList(growable: false),
      hotels: mapList(
        map['hotels'],
        'hotels',
      ).map(ProgramHotel.fromMap).toList(growable: false),
      counts: countsMap.map(
        (key, value) => MapEntry(key.toString(), (value as num).toInt()),
      ),
    );
  }

  final OrganizerProgramSettings program;
  final List<OrganizerFunctionDetail> functions;
  final List<ProgramStation> pickupPoints;
  final List<ProgramHotel> hotels;
  final Map<String, int> counts;
}

class ProgramGuestRow {
  const ProgramGuestRow({
    required this.guestId,
    required this.displayName,
    required this.groupIds,
    required this.invitationStatus,
    required this.rsvpStatus,
    required this.revision,
    this.householdId,
    this.contactId,
    this.phoneE164,
    this.backupPhoneE164,
    this.email,
    this.externalReference,
  });

  factory ProgramGuestRow.fromMap(Map<Object?, Object?> map) => ProgramGuestRow(
    guestId: requiredString(map, 'guestId'),
    displayName: requiredString(map, 'displayName'),
    householdId: map['householdId'] as String?,
    contactId: map['contactId'] as String?,
    phoneE164: map['phoneE164'] as String?,
    backupPhoneE164: map['backupPhoneE164'] as String?,
    email: map['email'] as String?,
    externalReference: map['externalReference'] as String?,
    groupIds: map['groupIds'] == null ? const [] : stringList(map['groupIds']),
    invitationStatus: requiredString(map, 'invitationStatus'),
    rsvpStatus: requiredString(map, 'rsvpStatus'),
    revision: requiredInt(map, 'revision'),
  );

  final String guestId;
  final String displayName;
  final String? householdId;

  /// Optional `organizerContacts` link; the program-scoped inbox uses it to
  /// attribute contact-linked threads to this program's guests.
  final String? contactId;
  final String? phoneE164;

  /// A second number to try. Nothing is sent to it.
  final String? backupPhoneE164;
  final String? email;
  final String? externalReference;
  final List<String> groupIds;
  final String invitationStatus;
  final String rsvpStatus;
  final int revision;
}

class ProgramHouseholdRow {
  const ProgramHouseholdRow({
    required this.householdId,
    required this.label,
    required this.memberGuestIds,
    required this.revision,
    this.contactGuestId,
  });

  factory ProgramHouseholdRow.fromMap(Map<Object?, Object?> map) =>
      ProgramHouseholdRow(
        householdId: requiredString(map, 'householdId'),
        label: requiredString(map, 'label'),
        memberGuestIds: stringList(map['memberGuestIds']),
        contactGuestId: map['contactGuestId'] as String?,
        revision: requiredInt(map, 'revision'),
      );

  final String householdId;
  final String label;
  final List<String> memberGuestIds;

  /// The member the household's link goes to; null when the contact was
  /// typed by name, or has not been read.
  final String? contactGuestId;
  final int revision;
}

/// One `programFunctionGuests` join row covering a paged guest. Missing rows
/// mean "implicitly invited, pending" for allGuests functions.
class ProgramFunctionGuestRow {
  const ProgramFunctionGuestRow({
    required this.guestId,
    required this.functionId,
    required this.invited,
    required this.rsvpStatus,
    required this.attendanceStatus,
    this.partySize,
  });

  factory ProgramFunctionGuestRow.fromMap(Map<Object?, Object?> map) =>
      ProgramFunctionGuestRow(
        guestId: requiredString(map, 'guestId'),
        functionId: requiredString(map, 'functionId'),
        invited: map['invited'] == true,
        rsvpStatus: requiredString(map, 'rsvpStatus'),
        attendanceStatus: requiredString(map, 'attendanceStatus'),
        partySize: map['partySize'] is num
            ? (map['partySize']! as num).toInt()
            : null,
      );

  final String guestId;
  final String functionId;
  final bool invited;
  final String rsvpStatus;
  final String attendanceStatus;
  final int? partySize;
}

class ProgramGuestGroupRow {
  const ProgramGuestGroupRow({
    required this.groupId,
    required this.label,
    required this.dimension,
    required this.memberCount,
    required this.revision,
    this.sortOrder,
    this.hotelId,
  });

  factory ProgramGuestGroupRow.fromMap(Map<Object?, Object?> map) =>
      ProgramGuestGroupRow(
        groupId: requiredString(map, 'groupId'),
        label: requiredString(map, 'label'),
        dimension: requiredString(map, 'dimension'),
        memberCount: map['memberCount'] is num
            ? (map['memberCount']! as num).toInt()
            : 0,
        sortOrder: map['sortOrder'] is num
            ? (map['sortOrder']! as num).toInt()
            : null,
        hotelId: map['hotelId'] is String ? map['hotelId']! as String : null,
        revision: requiredInt(map, 'revision'),
      );

  final String groupId;
  final String label;
  final String dimension;
  final int memberCount;
  final int? sortOrder;

  /// `programHotels` link — where this group stays; feeds distance-aware
  /// moment lead times.
  final String? hotelId;
  final int revision;
}

/// A program's guests plus the household/function/group joins needed to
/// render the household×function RSVP grid, from the guest directory read
/// model.
class ProgramGuestListPage {
  const ProgramGuestListPage({
    required this.programId,
    required this.guests,
    required this.households,
    required this.functionGuests,
    required this.groups,
  });

  /// The page from `programGuestDirectoryViews` rows (#2306): [guests] in
  /// the directory's name order, and the [households] and [groups] those
  /// guests name, as `listProgramGuests` returned them. Rows of another
  /// program or kind are ignored.
  factory ProgramGuestListPage.fromDirectoryRows({
    required String programId,
    required List<Map<Object?, Object?>> guests,
    required List<Map<Object?, Object?>> households,
    required List<Map<Object?, Object?>> groups,
  }) {
    final guestRows = [
      for (final row in guests)
        if (_directoryRow(row, programId, 'guest') case final guest?)
          (id: requiredString(row, 'sourceId'), guest: guest),
    ];
    final householdIds = {
      for (final row in guestRows) ?row.guest['householdId'] as String?,
    };
    final groupIds = {
      for (final row in guestRows)
        ...stringList(row.guest['groupIds'] ?? const <Object?>[]),
    };
    return ProgramGuestListPage(
      programId: programId,
      guests: [
        for (final row in guestRows)
          ProgramGuestRow.fromMap({...row.guest, 'guestId': row.id}),
      ],
      functionGuests: [
        for (final row in guestRows)
          for (final fn in mapList(row.guest['functions'], 'functions'))
            ProgramFunctionGuestRow.fromMap({...fn, 'guestId': row.id}),
      ],
      households: [
        for (final row in households)
          if (_directoryRow(row, programId, 'household') case final house?
              when householdIds.contains(row['sourceId']))
            ProgramHouseholdRow.fromMap({
              ...house,
              'householdId': row['sourceId'],
            }),
      ],
      groups: [
        for (final row in groups)
          if (_directoryRow(row, programId, 'group') case final group?
              when groupIds.contains(row['sourceId']))
            ProgramGuestGroupRow.fromMap({
              ...group,
              'groupId': row['sourceId'],
            }),
      ],
    );
  }

  final String programId;
  final List<ProgramGuestRow> guests;
  final List<ProgramHouseholdRow> households;
  final List<ProgramFunctionGuestRow> functionGuests;
  final List<ProgramGuestGroupRow> groups;
}

/// The [kind] object of one `programGuestDirectoryViews` row of [programId],
/// or null for a row of another program or kind.
Map<Object?, Object?>? _directoryRow(
  Map<Object?, Object?> row,
  String programId,
  String kind,
) {
  if (row['programId'] != programId || row['kind'] != kind) return null;
  return requiredMap(row[kind], 'program guest directory $kind');
}

/// Field keys for the manifest import column mapper. Labels are resolved
/// server-side; `groupLabels` accepts a comma/semicolon-separated list.
enum ProgramManifestField {
  displayName,
  phoneE164,
  email,
  externalReference,
  householdLabel,
  groupLabels,
  partyLabel,
  flightNumber,
  originIata,
  destinationIata,
  scheduledArrivalAt,
  passengers,
  luggageUnits,
  pickupPointLabel,
  destinationHotelName,
  destinationLabel,
}

class ProgramManifestImportResult {
  const ProgramManifestImportResult({
    required this.mode,
    required this.totalRows,
    required this.guestsCreated,
    required this.guestsUpdated,
    required this.legsCreated,
    required this.legsUpdated,
    required this.householdsCreated,
    required this.partiesCreated,
    required this.groupsCreated,
    required this.rowErrors,
    required this.alreadyApplied,
  });

  factory ProgramManifestImportResult.fromCallableData(Object? value) {
    final map = requiredMap(value, 'program manifest import');
    return ProgramManifestImportResult(
      mode: requiredString(map, 'mode'),
      totalRows: requiredInt(map, 'totalRows'),
      guestsCreated: requiredInt(map, 'guestsCreated'),
      guestsUpdated: requiredInt(map, 'guestsUpdated'),
      legsCreated: requiredInt(map, 'legsCreated'),
      legsUpdated: requiredInt(map, 'legsUpdated'),
      householdsCreated: requiredInt(map, 'householdsCreated'),
      partiesCreated: requiredInt(map, 'partiesCreated'),
      groupsCreated: requiredInt(map, 'groupsCreated'),
      rowErrors: mapList(map['rowErrors'], 'rowErrors')
          .map(
            (entry) => (
              index: requiredInt(entry, 'index'),
              message: requiredString(entry, 'message'),
              partyJourney: entry['partyJourney'] == null
                  ? null
                  : ProgramManifestPartyJourney.fromMap(
                      requiredMap(entry['partyJourney'], 'partyJourney'),
                    ),
            ),
          )
          .toList(growable: false),
      alreadyApplied: map['alreadyApplied'] == true,
    );
  }

  final String mode;
  final int totalRows;
  final int guestsCreated;
  final int guestsUpdated;
  final int legsCreated;
  final int legsUpdated;
  final int householdsCreated;
  final int partiesCreated;
  final int groupsCreated;

  /// Rows the server refused. [ProgramManifestRowError.partyJourney] is set
  /// when detaching that journey from its party would clear the row.
  final List<ProgramManifestRowError> rowErrors;
  final bool alreadyApplied;
}

/// One refused manifest row: its index, the reason, and the journey to
/// detach when the row is blocked by that journey's travel party.
typedef ProgramManifestRowError = ({
  int index,
  String message,
  ProgramManifestPartyJourney? partyJourney,
});

/// An existing journey whose ride-together party blocks a manifest row,
/// with the revision `detachProgramTravelLeg` expects.
class ProgramManifestPartyJourney {
  const ProgramManifestPartyJourney({
    required this.legId,
    required this.revision,
  });

  factory ProgramManifestPartyJourney.fromMap(Map<Object?, Object?> map) =>
      ProgramManifestPartyJourney(
        legId: requiredString(map, 'legId'),
        revision: requiredInt(map, 'revision'),
      );

  final String legId;
  final int revision;
}

/// The guest pages' accent colours.
enum ProgramBrandColor { rani, marigold, mehendi, rose, haldi }

/// How a program's guest pages look: colour, cover photo and the
/// planner's credit.
class ProgramBranding {
  const ProgramBranding({
    required this.color,
    required this.coverImagePath,
    required this.creditLine,
  });

  /// Read-time default for programs without branding.
  static const standard = ProgramBranding(
    color: ProgramBrandColor.rani,
    coverImagePath: null,
    creditLine: null,
  );

  factory ProgramBranding.fromMap(Object? value) {
    if (value is! Map<Object?, Object?>) return standard;
    return ProgramBranding(
      color:
          nullableEnum(value['color'], ProgramBrandColor.values) ??
          ProgramBrandColor.rani,
      coverImagePath: value['coverImagePath'] as String?,
      creditLine: value['creditLine'] as String?,
    );
  }

  final ProgramBrandColor color;
  final String? coverImagePath;
  final String? creditLine;

  Map<String, Object?> toJson() => {
    'color': color.name,
    'coverImagePath': coverImagePath,
    'creditLine': creditLine,
  };

  ProgramBranding copyWith({
    ProgramBrandColor? color,
    String? coverImagePath,
    String? creditLine,
    bool clearCredit = false,
  }) => ProgramBranding(
    color: color ?? this.color,
    coverImagePath: coverImagePath ?? this.coverImagePath,
    creditLine: clearCredit ? null : creditLine ?? this.creditLine,
  );
}

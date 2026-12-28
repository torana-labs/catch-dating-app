import 'package:collection/collection.dart';

enum HostAudienceSegment {
  newToOrganizer('new_to_organizer'),
  pastAttendee('past_attendee'),
  firstTimeAttendee('first_time_attendee'),
  repeatAttendee('repeat_attendee'),
  regular('regular'),
  lapsedRegular('lapsed_regular'),
  reliableAttendee('reliable_attendee'),
  needsConfirmation('needs_confirmation'),
  advocate('advocate'),
  highImpactAdvocate('high_impact_advocate'),
  whatsappReachable('whatsapp_reachable'),
  smsReachable('sms_reachable'),
  activeMember('active_member'),
  lapsedMember('lapsed_member'),
  memberNoRecentAttendance('member_no_recent_attendance'),
  frequentNonMember('frequent_non_member');

  const HostAudienceSegment(this.wireValue);

  final String wireValue;

  static HostAudienceSegment? fromWireValue(String value) {
    for (final segment in values) {
      if (segment.wireValue == value) return segment;
    }
    return null;
  }
}

/// The segments by what they are about. Choices from one group mean any of
/// them; choices from different groups must all hold. The server applies the
/// same groups to exports and saved groups (`organizerContactFilterGroups`).
enum HostAudienceFilterGroup {
  attendance([
    HostAudienceSegment.newToOrganizer,
    HostAudienceSegment.pastAttendee,
    HostAudienceSegment.firstTimeAttendee,
    HostAudienceSegment.repeatAttendee,
    HostAudienceSegment.regular,
    HostAudienceSegment.lapsedRegular,
  ]),
  reliability([
    HostAudienceSegment.reliableAttendee,
    HostAudienceSegment.needsConfirmation,
  ]),
  referrals([
    HostAudienceSegment.advocate,
    HostAudienceSegment.highImpactAdvocate,
  ]),
  reach([
    HostAudienceSegment.whatsappReachable,
    HostAudienceSegment.smsReachable,
  ]),
  membership([
    HostAudienceSegment.activeMember,
    HostAudienceSegment.lapsedMember,
    HostAudienceSegment.memberNoRecentAttendance,
    HostAudienceSegment.frequentNonMember,
  ]);

  const HostAudienceFilterGroup(this.segments);

  final List<HostAudienceSegment> segments;

  /// The chosen [segments] of each group that has any, in group order.
  static List<List<HostAudienceSegment>> chosen(
    Set<HostAudienceSegment> segments,
  ) => [
    for (final group in values)
      if (group.segments.any(segments.contains))
        group.segments.where(segments.contains).toList(growable: false),
  ];
}

enum HostAudienceSort {
  lastSeen('lastSeen'),
  mostAttended('mostAttended'),
  name('name');

  const HostAudienceSort(this.wireValue);

  final String wireValue;
}

class HostAudienceQuery {
  const HostAudienceQuery({
    this.search,
    this.segment,
    this.manualTagId,
    this.segments = const {},
    this.manualTagIds = const {},
    this.sort = HostAudienceSort.lastSeen,
  });

  final String? search;
  final HostAudienceSegment? segment;
  final String? manualTagId;
  final Set<HostAudienceSegment> segments;
  final Set<String> manualTagIds;
  final HostAudienceSort sort;

  /// Every segment asked for.
  Set<HostAudienceSegment> get allSegments => {...segments, ?segment};

  /// Every tag asked for; a person needs any one of them.
  Set<String> get allTagIds => {...manualTagIds, ?manualTagId};

  @override
  bool operator ==(Object other) =>
      other is HostAudienceQuery &&
      other.search == search &&
      other.segment == segment &&
      other.manualTagId == manualTagId &&
      const SetEquality<HostAudienceSegment>().equals(
        other.segments,
        segments,
      ) &&
      const SetEquality<String>().equals(other.manualTagIds, manualTagIds) &&
      other.sort == sort;

  @override
  int get hashCode => Object.hash(
    search,
    segment,
    manualTagId,
    sort,
    Object.hashAllUnordered(segments),
    Object.hashAllUnordered(manualTagIds),
  );
}

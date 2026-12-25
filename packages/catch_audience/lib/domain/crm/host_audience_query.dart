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

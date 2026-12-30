import 'package:catch_audience/domain/crm/host_audience_contact.dart';
import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:flutter/foundation.dart';

/// Whose People tab this is: still resolving, signed out, no organizer to
/// run, an organizer selected, or unable to read the organizers.
enum HostPeopleScope { loading, signedOut, noOrganizer, ready, error }

/// The signed-in account and the organizer the People tab shows.
@immutable
class HostPeopleOrganizer {
  const HostPeopleOrganizer({
    required this.scope,
    this.uid,
    this.organizer,
    this.error,
  });

  final HostPeopleScope scope;
  final String? uid;
  final Organizer? organizer;
  final Object? error;
}

/// The filter sheet's directory filters. Each one is a segment the audience
/// projection computes, so every count and list is exact.
enum HostPeopleFilter {
  everyone(null),
  regulars(HostAudienceSegment.regular),
  cameBack(HostAudienceSegment.repeatAttendee),
  newFaces(HostAudienceSegment.newToOrganizer),
  drifting(HostAudienceSegment.lapsedRegular);

  const HostPeopleFilter(this.segment);

  /// The projection segment behind the filter; null lists everyone.
  final HostAudienceSegment? segment;
}

/// The segments the filter sheet offers besides [HostPeopleFilter], by what
/// they are about. Texts are left out: organizers cannot send them.
const hostPeopleMoreFilters = {
  HostAudienceFilterGroup.reliability: [
    HostAudienceSegment.reliableAttendee,
    HostAudienceSegment.needsConfirmation,
  ],
  HostAudienceFilterGroup.referrals: [
    HostAudienceSegment.advocate,
    HostAudienceSegment.highImpactAdvocate,
  ],
  HostAudienceFilterGroup.membership: [
    HostAudienceSegment.activeMember,
    HostAudienceSegment.lapsedMember,
    HostAudienceSegment.memberNoRecentAttendance,
    HostAudienceSegment.frequentNonMember,
  ],
  HostAudienceFilterGroup.reach: [HostAudienceSegment.whatsappReachable],
};

/// Where the People list is: still reading, showing people, or unable to
/// read the directory.
enum HostPeopleStatus { loading, ready, error }

/// One filter and how many people it holds; null while counting.
@immutable
class HostPeopleFilterCount {
  const HostPeopleFilterCount({required this.filter, this.count});

  final HostPeopleFilter filter;
  final int? count;
}

/// A saved group, which the filter sheet opens on its own page.
@immutable
class HostPeopleGroup {
  const HostPeopleGroup({
    required this.audienceId,
    required this.name,
    this.count,
  });

  final String audienceId;
  final String name;

  /// People in the group at its last preview; null when never previewed.
  final int? count;
}

/// Everything the People list shows, as plain values.
@immutable
class HostPeopleState {
  const HostPeopleState({
    required this.status,
    this.filter = HostPeopleFilter.everyone,
    this.filters = const <HostPeopleFilterCount>[],
    this.more = const <HostAudienceSegment>{},
    this.moreCounts = const <HostAudienceSegment, int>{},
    this.tags = const <HostManualTag>[],
    this.tagIds = const <String>{},
    this.groups = const <HostPeopleGroup>[],
    this.people = const <HostAudienceContact>[],
    this.matchCount,
    this.atLeast = false,
    this.canLoadMore = false,
    this.loadingMore = false,
    this.loadMoreError,
    this.search = '',
    this.error,
  });

  final HostPeopleStatus status;
  final HostPeopleFilter filter;
  final List<HostPeopleFilterCount> filters;

  /// The other segments that are on.
  final Set<HostAudienceSegment> more;

  /// How many people each other segment holds.
  final Map<HostAudienceSegment, int> moreCounts;

  /// The organizer's tags.
  final List<HostManualTag> tags;

  /// The tags that are on; a person needs any one of them.
  final Set<String> tagIds;
  final List<HostPeopleGroup> groups;

  /// The people the filter and search match, most recent first.
  final List<HostAudienceContact> people;

  /// How many people match; null until the directory answers.
  final int? matchCount;

  /// The match count is a lower bound, not exact.
  final bool atLeast;
  final bool canLoadMore;
  final bool loadingMore;

  /// The next page could not be read; the people already listed stay.
  final Object? loadMoreError;
  final String search;
  final Object? error;

  /// Nobody is on the list, and no search or filter is hiding them.
  bool get firstVisit =>
      status == HostPeopleStatus.ready &&
      people.isEmpty &&
      !canLoadMore &&
      !loadingMore &&
      filtersOn == 0 &&
      search.trim().isEmpty;

  /// How many filters are on.
  int get filtersOn =>
      (filter == HostPeopleFilter.everyone ? 0 : 1) +
      more.length +
      tagIds.length;

  /// The other segments worth offering: those somebody is in, and those
  /// that are on, so a filter can always be taken off again.
  Map<HostAudienceFilterGroup, List<HostAudienceSegment>> get offered => {
    for (final MapEntry(key: group, value: segments)
        in hostPeopleMoreFilters.entries)
      if (segments.where(_offers).toList() case final shown
          when shown.isNotEmpty)
        group: shown,
  };

  bool _offers(HostAudienceSegment segment) =>
      more.contains(segment) || (moreCounts[segment] ?? 0) > 0;

  /// Everyone in the directory, for the pane header and the search hint.
  int? get total => filters
      .where((option) => option.filter == HostPeopleFilter.everyone)
      .firstOrNull
      ?.count;
}

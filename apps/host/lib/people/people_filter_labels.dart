import 'package:catch_audience/domain/crm/host_audience_query.dart';
import 'package:catch_host_app/people/people_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:intl/intl.dart';

/// The filter's name, on its row in the sheet and in the kicker.
String hostPeopleFilterLabel(AppLocalizations l10n, HostPeopleFilter filter) =>
    switch (filter) {
      HostPeopleFilter.everyone => l10n.hostPeopleFilterEveryone,
      HostPeopleFilter.regulars => l10n.hostPeopleFilterRegulars,
      HostPeopleFilter.newFaces => l10n.hostPeopleFilterNew,
      HostPeopleFilter.drifting => l10n.hostPeopleFilterDrifting,
    };

/// What a group of segments is about, over its choices in the sheet and on
/// a saved group's rule.
String hostPeopleFilterGroupLabel(
  AppLocalizations l10n,
  HostAudienceFilterGroup group,
) => switch (group) {
  HostAudienceFilterGroup.attendance => l10n.hostPeopleFilterAttendance,
  HostAudienceFilterGroup.reliability => l10n.hostPeopleFilterReliability,
  HostAudienceFilterGroup.referrals => l10n.hostPeopleFilterReferrals,
  HostAudienceFilterGroup.reach => l10n.hostPeopleFilterReach,
  HostAudienceFilterGroup.membership => l10n.hostPeopleFilterMembership,
};

/// A segment's name, the same words the guest list uses for its labels.
String hostPeopleSegmentLabel(
  AppLocalizations l10n,
  HostAudienceSegment segment,
) => switch (segment) {
  HostAudienceSegment.newToOrganizer => l10n.hostPeopleFilterNew,
  HostAudienceSegment.pastAttendee => l10n.hostPeopleSegmentCameBefore,
  HostAudienceSegment.firstTimeAttendee => l10n.hostPeopleSegmentOnce,
  HostAudienceSegment.repeatAttendee => l10n.hostPeopleSegmentTwice,
  HostAudienceSegment.regular => l10n.hostPeopleFilterRegulars,
  HostAudienceSegment.lapsedRegular => l10n.hostPeopleFilterDrifting,
  HostAudienceSegment.reliableAttendee =>
    l10n.hostsOperationalRosterInsightReliable,
  HostAudienceSegment.needsConfirmation =>
    l10n.hostsOperationalRosterInsightNeedsConfirmation,
  HostAudienceSegment.advocate => l10n.hostsOperationalRosterInsightAdvocate,
  HostAudienceSegment.highImpactAdvocate =>
    l10n.hostsOperationalRosterInsightHighImpactAdvocate,
  HostAudienceSegment.whatsappReachable => l10n.hostPeopleSegmentWhatsapp,
  HostAudienceSegment.smsReachable => l10n.hostPeopleSegmentTexts,
  HostAudienceSegment.activeMember => l10n.membershipsBadgeMember,
  HostAudienceSegment.lapsedMember => l10n.hostPeopleSegmentPastMember,
  HostAudienceSegment.memberNoRecentAttendance =>
    l10n.hostPeopleSegmentQuietMember,
  HostAudienceSegment.frequentNonMember => l10n.hostPeopleSegmentFrequentGuest,
};

/// "A or B or C": names of which any one is enough.
String hostPeopleAnyOf(AppLocalizations l10n, Iterable<String> names) =>
    names.reduce(
      (first, second) =>
          l10n.hostPeopleFilterEither(first: first, second: second),
    );

/// The filters in use, as "Regulars · Core crew or Brings snacks · Reliable":
/// the ones that must all hold apart, the ones of which any is enough
/// together.
String hostPeopleFiltersLabel(AppLocalizations l10n, HostPeopleState state) {
  final tags = [
    for (final tag in state.tags)
      if (state.tagIds.contains(tag.tagId)) tag.label,
  ];
  final parts = [
    if (state.filter != HostPeopleFilter.everyone)
      hostPeopleFilterLabel(l10n, state.filter),
    if (tags.isNotEmpty) hostPeopleAnyOf(l10n, tags),
    for (final group in HostAudienceFilterGroup.chosen(state.more))
      hostPeopleAnyOf(l10n, [
        for (final segment in group) hostPeopleSegmentLabel(l10n, segment),
      ]),
  ];
  return parts.isEmpty
      ? hostPeopleFilterLabel(l10n, HostPeopleFilter.everyone)
      : parts.join(' · ');
}

/// "Everyone · 1,284, most recent first", or the search being run.
String hostPeopleKicker(
  AppLocalizations l10n,
  NumberFormat numbers,
  HostPeopleState state,
) {
  final label = hostPeopleFiltersLabel(l10n, state);
  final count = state.matchCount;
  if (state.search.trim().isNotEmpty) {
    return l10n.hostPeopleKickerSearch(query: state.search.trim());
  }
  if (count == null) return l10n.hostPeopleKickerPlain(filter: label);
  return l10n.hostPeopleKicker(
    filter: label,
    count: state.atLeast
        ? l10n.hostPeopleCountAtLeast(count: numbers.format(count))
        : numbers.format(count),
  );
}

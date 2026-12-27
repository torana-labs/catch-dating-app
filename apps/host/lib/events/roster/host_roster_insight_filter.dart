import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';

/// @feature guest-list-labels
enum HostRosterInsightFilter {
  all,
  firstTime,
  returning,
  regular,
  reEngaging,
  reliable,
  needsConfirmation,
  advocate,
  topCatchSpender,
  member,
}

/// @feature guest-list-labels
bool hostRosterInsightMatches(
  HostRosterInsightFilter filter,
  HostEventRosterInsight? insight,
) {
  if (filter == HostRosterInsightFilter.all) return true;
  // Paid members are labeled even before attendance history is available.
  if (filter == HostRosterInsightFilter.member) {
    return insight?.signals.contains(HostRosterInsightSignal.member) ?? false;
  }
  if (insight?.availability != HostRosterInsightAvailability.ready) {
    return false;
  }
  final signals = insight!.signals;
  return switch (filter) {
    HostRosterInsightFilter.all => true,
    HostRosterInsightFilter.firstTime => signals.contains(
      HostRosterInsightSignal.firstTime,
    ),
    HostRosterInsightFilter.returning => signals.contains(
      HostRosterInsightSignal.returning,
    ),
    HostRosterInsightFilter.regular => signals.contains(
      HostRosterInsightSignal.regular,
    ),
    HostRosterInsightFilter.reEngaging => signals.contains(
      HostRosterInsightSignal.reEngaging,
    ),
    HostRosterInsightFilter.reliable => signals.contains(
      HostRosterInsightSignal.reliable,
    ),
    HostRosterInsightFilter.needsConfirmation => signals.contains(
      HostRosterInsightSignal.needsConfirmation,
    ),
    HostRosterInsightFilter.advocate =>
      signals.contains(HostRosterInsightSignal.advocate) ||
          signals.contains(HostRosterInsightSignal.highImpactAdvocate),
    HostRosterInsightFilter.topCatchSpender => signals.contains(
      HostRosterInsightSignal.topCatchSpender,
    ),
    HostRosterInsightFilter.member => signals.contains(
      HostRosterInsightSignal.member,
    ),
  };
}

/// The labels a guest list can be narrowed to, most useful first.
/// @feature guest-list-labels
const hostGuestListLabelFilters = [
  HostRosterInsightFilter.firstTime,
  HostRosterInsightFilter.member,
  HostRosterInsightFilter.regular,
  HostRosterInsightFilter.needsConfirmation,
  HostRosterInsightFilter.reEngaging,
  HostRosterInsightFilter.topCatchSpender,
  HostRosterInsightFilter.advocate,
  HostRosterInsightFilter.reliable,
  HostRosterInsightFilter.returning,
];

/// The labels the door can be narrowed to: the ones its rows show.
/// @feature guest-list-labels
const hostDoorLabelFilters = [
  HostRosterInsightFilter.firstTime,
  HostRosterInsightFilter.member,
  HostRosterInsightFilter.regular,
  HostRosterInsightFilter.reEngaging,
  HostRosterInsightFilter.advocate,
];

/// @feature guest-list-labels
int hostRosterInsightFilterCount(
  HostRosterInsightFilter filter,
  Iterable<HostEventRosterInsight?> insights,
) => insights
    .where((insight) => hostRosterInsightMatches(filter, insight))
    .length;

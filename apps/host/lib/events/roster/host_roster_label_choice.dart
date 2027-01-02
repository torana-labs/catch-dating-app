import 'dart:async';

import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The end of a guest list's heading: whose label it is narrowed to, which
/// opens the choices. Everyone comes first, then each label somebody on the
/// list has, with how many. The label in use stays, at zero if need be, so it
/// can always be put back.
///
/// Null when nobody on the list has a label.
CatchSectionAction? hostRosterLabelChoice(
  BuildContext context, {
  // One entry per guest on the list; null for a guest without labels yet.
  required Iterable<HostEventRosterInsight?> insights,
  required HostRosterInsightFilter selected,
  required ValueChanged<HostRosterInsightFilter> onSelected,
  // The labels offered, in order.
  List<HostRosterInsightFilter> filters = hostGuestListLabelFilters,
}) {
  final l10n = context.l10n;
  final counts = {
    for (final filter in filters)
      filter: hostRosterInsightFilterCount(filter, insights),
  }..removeWhere((filter, count) => count == 0 && filter != selected);
  if (counts.isEmpty) return null;
  Future<void> choose() async {
    final choice = await showCatchSelectionSheet<HostRosterInsightFilter>(
      context: context,
      title: l10n.hostPeopleShowLabel,
      value: selected,
      items: [
        for (final MapEntry(key: filter, value: count) in {
          HostRosterInsightFilter.all: insights.length,
          ...counts,
        }.entries)
          CatchSelectionMenuItem(
            value: filter,
            label: hostRosterFilterText(l10n, filter),
            sublabel: l10n.hostRosterLabelsCount(count: count),
          ),
      ],
    );
    if (choice != null) onSelected(choice);
  }

  return CatchSectionAction(
    label: hostRosterFilterText(l10n, selected),
    onPressed: () => unawaited(choose()),
  );
}

/// The words of one filter.
String hostRosterFilterText(
  AppLocalizations l10n,
  HostRosterInsightFilter filter,
) => switch (filter) {
  HostRosterInsightFilter.all => l10n.hostRosterLabelsEveryone,
  HostRosterInsightFilter.firstTime =>
    l10n.hostsOperationalRosterInsightFirstTime,
  HostRosterInsightFilter.returning =>
    l10n.hostsOperationalRosterInsightReturning,
  HostRosterInsightFilter.regular => l10n.hostsOperationalRosterInsightRegular,
  HostRosterInsightFilter.reEngaging =>
    l10n.hostsOperationalRosterInsightReEngaging,
  HostRosterInsightFilter.reliable =>
    l10n.hostsOperationalRosterInsightReliable,
  HostRosterInsightFilter.needsConfirmation =>
    l10n.hostsOperationalRosterInsightNeedsConfirmation,
  HostRosterInsightFilter.advocate =>
    l10n.hostsOperationalRosterInsightAdvocate,
  HostRosterInsightFilter.topCatchSpender =>
    l10n.hostsOperationalRosterInsightTopCatchSpender,
  HostRosterInsightFilter.member => l10n.hostMembershipsRosterMembers,
};

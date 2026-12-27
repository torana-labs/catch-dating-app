import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Narrows a list of guests to one label: All, then each label somebody on
/// the list has, with how many, on one line that scrolls on a phone. The
/// label in use stays, at zero if need be, so it can always be put back.
/// @feature guest-list-labels
class HostRosterLabelFilterBar extends StatelessWidget {
  const HostRosterLabelFilterBar({
    super.key,
    required this.insights,
    required this.selected,
    required this.onSelected,
    this.filters = hostGuestListLabelFilters,
  });

  /// One entry per guest on the list; null for a guest without labels yet.
  final Iterable<HostEventRosterInsight?> insights;
  final HostRosterInsightFilter selected;
  final ValueChanged<HostRosterInsightFilter> onSelected;

  /// The labels offered, in order.
  final List<HostRosterInsightFilter> filters;

  /// The labels to offer, each with how many guests have it.
  List<(HostRosterInsightFilter, int)> get _shown => [
    for (final filter in filters)
      if ((filter, hostRosterInsightFilterCount(filter, insights))
          case final option when option.$2 > 0 || filter == selected)
        option,
  ];

  /// Whether there is a label to narrow to; a page leaves the bar out
  /// otherwise, so it keeps no gap for it.
  bool get hasLabels => _shown.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchRail(
      label: l10n.hostPeopleShowLabel,
      children: [
        for (final (filter, count) in [
          (HostRosterInsightFilter.all, insights.length),
          ..._shown,
        ])
          CatchChip.choice(
            key: ValueKey<String>('host-roster-label-${filter.name}'),
            label: hostRosterFilterText(l10n, filter),
            count: count,
            selected: filter == selected,
            mode: CatchChipMode.single,
            size: CatchChipSize.sm,
            onPressed: () => onSelected(filter),
          ),
      ],
    );
  }
}

/// The words of one filter.
/// @feature guest-list-labels
String hostRosterFilterText(
  AppLocalizations l10n,
  HostRosterInsightFilter filter,
) => switch (filter) {
  HostRosterInsightFilter.all => l10n.hostsOperationalRosterInsightsFilterAll,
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

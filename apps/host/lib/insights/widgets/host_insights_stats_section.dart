import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The stats side by side, in equal widths.
class HostInsightsStatsSection extends StatelessWidget {
  const HostInsightsStatsSection({super.key, required this.stats});

  final List<HostInsightsStat> stats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchMetricSection(
      children: [
        for (final stat in stats)
          HostAnalyticsMetricTile(
            label: switch (stat.kind) {
              HostInsightsStatKind.bookings => l10n.hostTodayStatBookings,
              HostInsightsStatKind.ticketSales => l10n.hostTodayStatTicketSales,
              HostInsightsStatKind.cameBack => l10n.hostInsightsCameBack,
              HostInsightsStatKind.followers => l10n.hostOrganizerStatFollowers,
            },
            value: stat.value,
            previousValue: stat.previousValue,
            currencyCode: stat.currencyCode,
            figure: stat.figure,
          ),
      ],
    );
  }
}

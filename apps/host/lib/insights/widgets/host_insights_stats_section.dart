import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The stats two to a row, in equal widths; four stats make two rows.
class HostInsightsStatsSection extends StatelessWidget {
  const HostInsightsStatsSection({super.key, required this.stats});

  final List<HostInsightsStat> stats;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchStack(
      children: [
        for (var start = 0; start < stats.length; start += 2)
          CatchStack(
            direction: CatchStackDirection.row,
            equal: true,
            children: [
              for (final stat in stats.skip(start).take(2))
                HostAnalyticsMetricTile(
                  label: switch (stat.kind) {
                    HostInsightsStatKind.bookings => l10n.hostTodayStatBookings,
                    HostInsightsStatKind.ticketSales =>
                      l10n.hostTodayStatTicketSales,
                    HostInsightsStatKind.cameBack => l10n.hostInsightsCameBack,
                    HostInsightsStatKind.followers =>
                      l10n.hostOrganizerStatFollowers,
                  },
                  value: stat.value,
                  previousValue: stat.previousValue,
                  currencyCode: stat.currencyCode,
                  figure: stat.figure,
                ),
            ],
          ),
      ],
    );
  }
}

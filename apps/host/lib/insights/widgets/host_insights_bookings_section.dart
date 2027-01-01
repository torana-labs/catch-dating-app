import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/parts/host_analytics_bar_indicator.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Bookings over the period, a bar for each day or week.
class HostInsightsBookingsSection extends StatelessWidget {
  const HostInsightsBookingsSection({super.key, required this.state});

  final HostInsightsState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final bookingsTitle = state.daily
        ? l10n.hostInsightsBookingsEachDay
        : l10n.hostInsightsBookingsEachWeek;
    return CatchSection(
      title: bookingsTitle,
      empty: l10n.hostInsightsBookingsEmpty,
      children: [
        if (state.hasBookings)
          HostAnalyticsBarIndicator(
            bars: state.bars,
            label: bookingsTitle,
            daily: state.daily,
          ),
      ],
    );
  }
}

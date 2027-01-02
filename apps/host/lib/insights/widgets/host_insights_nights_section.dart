import 'package:catch_insights/parts/host_analytics_night_row.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The period's events, fullest first.
class HostInsightsNightsSection extends StatelessWidget {
  const HostInsightsNightsSection({
    super.key,
    required this.nights,
    required this.onOpenNight,
    this.showMonths = false,
  });

  final List<HostAnalyticsNight> nights;
  final ValueChanged<HostAnalyticsNight> onOpenNight;

  /// True for a period that spans several months.
  final bool showMonths;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      title: l10n.hostInsightsFullestNightsTitle,
      empty: l10n.hostInsightsFullestNightsEmpty,
      children: [
        for (final night in nights)
          HostAnalyticsNightRow(
            key: ValueKey<String>('host-insights-night-${night.eventId}'),
            night: night,
            showMonth: showMonths,
            onTap: () => onOpenNight(night),
          ),
      ],
    );
  }
}

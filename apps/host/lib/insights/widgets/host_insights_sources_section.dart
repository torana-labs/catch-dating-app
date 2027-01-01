import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/parts/host_analytics_source_meter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// Where the page's visitors came from; nothing before the first one.
class HostInsightsSourcesSection extends StatelessWidget {
  const HostInsightsSourcesSection({super.key, required this.state});

  final HostInsightsState state;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!state.hasSources && !state.hasVisits && !state.hasSearches) {
      return const SizedBox.shrink();
    }
    return CatchSection(
      title: l10n.hostInsightsSourcesTitle,
      children: [
        if (state.hasSources)
          HostAnalyticsSourceMeter(
            shares: state.sources,
            label: l10n.hostInsightsSourcesTitle,
          ),
        if (state.hasVisits)
          CatchIndexRow(
            key: const ValueKey<String>('host-insights-visits'),
            title: l10n.hostInsightsVisits(count: state.visits),
            subtitle: l10n.hostInsightsLinkClicks(count: state.linkClicks),
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
        if (state.hasSearches)
          CatchIndexRow(
            key: const ValueKey<String>('host-insights-searches'),
            title: l10n.hostInsightsSearches(count: state.searchAppearances),
            onTap: null,
            end: const CatchRowEnd.none(),
          ),
      ],
    );
  }
}

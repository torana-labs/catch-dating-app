import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_insights/parts/host_analytics_source_meter.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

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
        for (final (key, title, count) in [
          if (state.hasVisits) ...[
            ('visits', l10n.hostInsightsVisits, state.visits),
            ('link-clicks', l10n.hostInsightsLinkClicks, state.linkClicks),
          ],
          if (state.hasSearches)
            ('searches', l10n.hostInsightsSearches, state.searchAppearances),
        ])
          CatchIndexRow(
            key: ValueKey<String>('host-insights-$key'),
            title: title,
            onTap: null,
            end: CatchRowEnd.value(
              NumberFormat.decimalPattern(
                Localizations.localeOf(context).toLanguageTag(),
              ).format(count),
            ),
          ),
      ],
    );
  }
}

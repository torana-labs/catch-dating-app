import 'package:catch_host_app/insights/host_insights_state.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

/// The numbers the period does not change.
class HostInsightsAllTimeSection extends StatelessWidget {
  const HostInsightsAllTimeSection({
    super.key,
    required this.all,
    this.onOpenReviews,
    this.onOpenCameBack,
  });

  final HostInsightsAllTime all;
  final VoidCallback? onOpenReviews;
  final VoidCallback? onOpenCameBack;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final locale = Localizations.localeOf(context).toLanguageTag();
    String allTimeCount(int? value) =>
        value == null ? '–' : NumberFormat.decimalPattern(locale).format(value);
    return CatchSection(
      title: l10n.hostsHostAnalyticsLabelAllTime,
      children: [
        CatchLinkRow(
          key: const ValueKey<String>('host-insights-rating'),
          title: l10n.hostInsightsRating,
          support: (all.toAnswer ?? 0) == 0
              ? l10n.hostInsightsRatingReviews(count: all.reviewCount)
              : l10n.hostInsightsRatingToAnswer(
                  reviews: l10n.hostInsightsRatingReviews(
                    count: all.reviewCount,
                  ),
                  count: all.toAnswer ?? 0,
                ),
          value: switch (all.rating) {
            final rating? => NumberFormat('0.0', locale).format(rating),
            null => null,
          },
          onTap: onOpenReviews,
        ),
        CatchFactRow(
          label: l10n.hostOrganizerStatFollowers,
          value: allTimeCount(all.followers),
        ),
        CatchFactRow(
          label: l10n.hostsHostOrganizerLabelEventsHosted,
          value: allTimeCount(all.eventsHosted),
        ),
        if (all.showsCameBack)
          CatchLinkRow(
            key: const ValueKey<String>('host-insights-came-back'),
            title: l10n.hostInsightsCameBackAllTime,
            support: l10n.hostInsightsCameBackAllTimeNote,
            value: allTimeCount(all.cameBack),
            onTap: onOpenCameBack,
          ),
      ],
    );
  }
}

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
        CatchIndexRow(
          key: const ValueKey<String>('host-insights-rating'),
          title: l10n.hostInsightsRating,
          subtitle: (all.toAnswer ?? 0) == 0
              ? l10n.hostInsightsRatingReviews(count: all.reviewCount)
              : l10n.hostInsightsRatingToAnswer(
                  reviews: l10n.hostInsightsRatingReviews(
                    count: all.reviewCount,
                  ),
                  count: all.toAnswer ?? 0,
                ),
          end: switch (all.rating) {
            final rating? => CatchRowEnd.value(
              NumberFormat('0.0', locale).format(rating),
            ),
            null => const CatchRowEnd.opens(),
          },
          onTap: onOpenReviews,
        ),
        CatchIndexRow(
          title: l10n.hostOrganizerStatFollowers,
          end: CatchRowEnd.value(allTimeCount(all.followers)),
          onTap: null,
        ),
        CatchIndexRow(
          title: l10n.hostsHostOrganizerLabelEventsHosted,
          end: CatchRowEnd.value(allTimeCount(all.eventsHosted)),
          onTap: null,
        ),
        if (all.showsCameBack)
          CatchIndexRow(
            key: const ValueKey<String>('host-insights-came-back'),
            title: l10n.hostInsightsCameBackAllTime,
            subtitle: l10n.hostInsightsCameBackAllTimeNote,
            end: CatchRowEnd.value(allTimeCount(all.cameBack)),
            onTap: onOpenCameBack,
          ),
      ],
    );
  }
}

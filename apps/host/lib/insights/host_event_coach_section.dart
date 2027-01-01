import 'package:catch_formats/domain/event_success_models.dart';
import 'package:catch_insights/parts/host_analytics_metric_tile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// The post-event coach on an event report: the overall score, check-in,
/// intro coverage, guests who picked someone, chats started after a match
/// and host help.
///
/// It draws [brief] when the event's scorecard came back, or only
/// [withheld] (the server's line) when fewer guests checked in than the
/// group-size floor. It reads and writes nothing.
class HostEventCoachSection extends StatelessWidget {
  const HostEventCoachSection({super.key, this.brief, this.withheld})
    : assert(
        (brief == null) != (withheld == null),
        'Pass a brief or why it is withheld.',
      );

  final EventSuccessBrief? brief;
  final String? withheld;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final title =
        l10n.eventSuccessEventSuccessFeatureBlocksTitlePostEventHostReport;
    final brief = this.brief;
    if (brief == null) {
      return CatchSection(
        key: const ValueKey<String>('host-event-coach-withheld'),
        title: title,
        children: [CatchText(withheld ?? '', tone: CatchTextTone.secondary)],
      );
    }
    final scorecard = brief.scorecard;
    final rates = [
      (l10n.hostEventCoachOverall, scorecard.experienceScore),
      (
        l10n.eventSuccessEventSuccessFeatureBlocksLabelCheckIn16e104,
        scorecard.checkInRate,
      ),
      (
        l10n.eventSuccessEventSuccessFeatureBlocksLabelIntroCoverage,
        scorecard.introCoverageRate,
      ),
      (
        l10n.eventSuccessEventSuccessFeatureBlocksLabelCaughtSomeone,
        scorecard.caughtSomeoneRate,
      ),
      (
        l10n.eventSuccessEventSuccessFeatureBlocksLabelChatStart,
        scorecard.chatStartRate,
      ),
      (
        l10n.eventSuccessEventSuccessFeatureBlocksLabelHostHelp,
        scorecard.wingmanRequestRate,
      ),
    ];
    return CatchSection(
      key: const ValueKey<String>('host-event-coach'),
      title: title,
      // The tiles are boxes of their own.
      dividers: CatchSectionPlacement.none,
      children: [
        CatchMetricSection(
          children: [
            for (final (label, rate) in rates)
              HostAnalyticsMetricTile(
                label: label,
                value: (rate * 100).round(),
                figure: HostAnalyticsFigure.percent,
              ),
          ],
        ),
      ],
    );
  }
}

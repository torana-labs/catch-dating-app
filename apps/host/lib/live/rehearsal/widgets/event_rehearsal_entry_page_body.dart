import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_copy.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_rehearsal_configuration.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What will be rehearsed: the event, what to practice and what is in it, each
/// a way to change it.
class EventRehearsalEntryPageBody extends StatelessWidget {
  const EventRehearsalEntryPageBody({
    super.key,
    required this.configuration,
    required this.onChooseSource,
    required this.onChooseScenario,
    required this.onCustomise,
  });

  final EventRehearsalConfiguration configuration;
  final VoidCallback onChooseSource;
  final VoidCallback onChooseScenario;
  final VoidCallback onCustomise;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final source = configuration.sourceEvent;
    final sourceDescription = configuration.isCustom
        ? l10n.hostRehearsalCustomDescription
        : source == null
        ? l10n.hostRehearsalSampleDescription
        : l10n.hostRehearsalCopiedDescription;
    return CatchSectionList(
      emptyStateOmitted: true,
      children: [
        CatchStack(
          gap: CatchStackGap.g8,
          children: [
            CatchText(
              source == null
                  ? l10n.hostRehearsalEntrySample
                  : l10n.hostRehearsalEntryUpcoming,
              variant: CatchTextVariant.pageTitle,
            ),
            CatchText(
              l10n.hostRehearsalEntryExplanation,
              tone: CatchTextTone.secondary,
            ),
          ],
        ),
        CatchSection(
          title: source == null
              ? l10n.hostRehearsalSampleLabel
              : l10n.hostRehearsalUpcomingLabel,
          footer: source == null
              ? null
              : CatchText(
                  sourceDescription,
                  variant: CatchTextVariant.bodySmall,
                  tone: CatchTextTone.secondary,
                ),
          children: [
            CatchLinkRow(
              key: const ValueKey('rehearsal.source'),
              title: eventRehearsalConfigurationTitle(l10n, configuration),
              support: source == null
                  ? sourceDescription
                  : l10n.hostRehearsalSourceDetails(
                      date: AppTimeFormatters.weekdayDayMonth(source.startTime),
                      time: AppTimeFormatters.time(source.startTime),
                      venue: source.locationName,
                      count:
                          configuration.sourceGuestCount ??
                          source.signedUpCount,
                    ),
              onTap: onChooseSource,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostRehearsalScenarioLabel,
          children: [
            CatchLinkRow(
              key: const ValueKey('rehearsal.scenario'),
              title: eventRehearsalScenarioTitle(l10n, configuration.scenario),
              support: eventRehearsalScenarioBody(l10n, configuration.scenario),
              onTap: onChooseScenario,
            ),
          ],
        ),
        CatchSection(
          children: [
            CatchLinkRow(
              key: const ValueKey('rehearsal.customise'),
              title: l10n.hostRehearsalCustomise,
              support: configuration.isCustom
                  ? l10n.hostRehearsalCustomisedSummary
                  : l10n.hostRehearsalCustomiseSummary,
              onTap: onCustomise,
            ),
          ],
        ),
        if (!configuration.hasValidDuration)
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l10n.hostRehearsalDurationLimit,
          ),
        if (!configuration.useSimulatedGuests &&
            (configuration.actorCount < 2 || configuration.actorCount > 50))
          CatchNotice.inline(
            tone: CatchNoticeTone.warning,
            body: l10n.hostRehearsalRosterLimit(
              count: configuration.actorCount,
            ),
          ),
      ],
    );
  }
}

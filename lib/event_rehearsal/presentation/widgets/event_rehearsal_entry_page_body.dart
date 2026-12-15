import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/live/domain/event_rehearsal_configuration.dart';
import 'package:catch_dating_app/event_rehearsal/presentation/event_rehearsal_copy.dart';
import 'package:catch_dating_app/event_rehearsal/presentation/widgets/event_rehearsal_choice_tile.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

class EventRehearsalEntryPageBody extends StatelessWidget {
  const EventRehearsalEntryPageBody({
    super.key,
    required this.configuration,
    required this.onChooseSource,
    required this.onChooseScenario,
    required this.onCustomise,
  });

  final EventRehearsalConfiguration configuration;
  final VoidCallback? onChooseSource;
  final VoidCallback? onChooseScenario;
  final VoidCallback? onCustomise;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final source = configuration.sourceEvent;
    final sourceDescription = configuration.isCustom
        ? l10n.hostRehearsalCustomDescription
        : source == null
        ? l10n.hostRehearsalSampleDescription
        : l10n.hostRehearsalCopiedDescription;
    return CatchStack(
      gap: CatchStackGap.section,
      children: [
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            CatchStack(
              direction: CatchStackDirection.row,
              wrap: true,
              children: [
                CatchBadge(
                  label: l10n.hostEventsRehearsalBadge,
                  tone: CatchBadgeTone.warning,
                  size: CatchBadgeSize.md,
                ),
              ],
            ),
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
          ],
        ),
        CatchSection(
          title: source == null
              ? l10n.hostRehearsalSampleLabel
              : l10n.hostRehearsalUpcomingLabel,
          dividers: CatchSectionPlacement.none,
          children: [
            EventRehearsalChoiceTile(
              title: eventRehearsalConfigurationTitle(l10n, configuration),
              description: source == null
                  ? sourceDescription
                  : '${l10n.hostRehearsalSourceDetails(date: AppTimeFormatters.shortDate(source.startTime), time: AppTimeFormatters.time(source.startTime), venue: source.locationName, count: configuration.sourceGuestCount ?? source.signedUpCount)}\n\n$sourceDescription',
              onTap: onChooseSource,
            ),
          ],
        ),
        CatchSection(
          title: l10n.hostRehearsalScenarioLabel,
          dividers: CatchSectionPlacement.none,
          children: [
            EventRehearsalChoiceTile(
              title: eventRehearsalScenarioTitle(l10n, configuration.scenario),
              description: eventRehearsalScenarioBody(
                l10n,
                configuration.scenario,
              ),
              onTap: onChooseScenario,
            ),
          ],
        ),
        CatchStack(
          gap: CatchStackGap.g16,
          children: [
            EventRehearsalChoiceTile(
              title: l10n.hostRehearsalCustomise,
              description: configuration.isCustom
                  ? l10n.hostRehearsalCustomisedSummary
                  : l10n.hostRehearsalCustomiseSummary,
              onTap: onCustomise,
            ),
            if (!configuration.hasValidDuration)
              CatchNotice.inline(
                tone: CatchNoticeTone.warning,
                icon: CatchIcons.info,
                body: l10n.hostRehearsalDurationLimit,
              ),
            if (!configuration.useSimulatedGuests &&
                (configuration.actorCount < 2 || configuration.actorCount > 50))
              CatchNotice.inline(
                tone: CatchNoticeTone.warning,
                icon: CatchIcons.info,
                body: l10n.hostRehearsalRosterLimit(
                  count: configuration.actorCount,
                ),
              ),
          ],
        ),
      ],
    );
  }
}

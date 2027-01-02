import 'package:catch_l10n/l10n.dart';
import 'package:catch_organizers/domain/agent_activity.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_banner.dart';
import 'package:catch_platform/time/time_formatters.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

/// What one agent did in the last 30 days, newest first: what, when, how many
/// people it covered and how it ended. Above it, how much guest data the
/// agent has read today.
class OrganizerAgentActivityBody extends StatelessWidget {
  const OrganizerAgentActivityBody({
    super.key,
    required this.log,
    required this.loadingMore,
    this.moreError,
    required this.onMore,
  });

  final AgentActivityLog log;

  final bool loadingMore;

  /// Why the next page did not load.
  final Object? moreError;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String people(int count) =>
        l10n.hostOrganizerAgentsActivityPeople(count: count);
    return CatchPageBody.screen(
      gap: CatchPageBodyGap.tight,
      children: [
        CatchSection(
          title: l10n.hostOrganizerAgentsActivityPeriod,
          note: l10n.hostOrganizerAgentsActivityToday(
            used: [
              people(log.peopleToday),
              if (log.filesToday > 0)
                l10n.hostOrganizerAgentsActivityFiles(count: log.filesToday),
            ].join(' · '),
          ),
          empty: l10n.hostOrganizerAgentsActivityEmpty,
          children: [
            for (final entry in log.entries)
              CatchFactRow(
                key: ValueKey<String>('organizer-agent-did-${entry.id}'),
                label: organizerAgentActionLabel(l10n, entry.action),
                value: [
                  AppTimeFormatters.monthDayTime(entry.at.toLocal()),
                  if (entry.people > 0) people(entry.people),
                  if (entry.outcome case final outcome?)
                    organizerAgentOutcomeLabel(l10n, outcome),
                ].join(' · '),
              ),
          ],
        ),
        if (log.nextCursor != null) ...[
          if (moreError case final error?)
            CatchLocalizedErrorBanner(
              error,
              context: AppErrorContext.organizer,
            ),
          CatchButton(
            key: const ValueKey<String>('organizer-agent-activity-more'),
            label: l10n.hostOrganizerAgentsActivityMore,
            variant: CatchButtonVariant.secondary,
            status: loadingMore
                ? CatchButtonStatus.loading
                : CatchButtonStatus.idle,
            onPressed: onMore,
          ),
        ],
      ],
    );
  }
}

/// What an agent did, by the command catalog's id
/// (contracts/commands/catalog.json). An id this version does not know is
/// "Used a tool".
String organizerAgentActionLabel(AppLocalizations l10n, String action) =>
    switch (action) {
      'event.plan' || 'event.draft' => l10n.hostOrganizerAgentsDidEventDraft,
      'promotion.create-kit' => l10n.hostOrganizerAgentsDidPromotionKit,
      'guests.import-list' => l10n.hostOrganizerAgentsDidGuestImport,
      'message.event-update' => l10n.hostOrganizerAgentsDidEventUpdate,
      'approvals.status' => l10n.hostOrganizerAgentsDidApprovalsStatus,
      'events.list' => l10n.hostOrganizerAgentsDidEventsList,
      'events.get' => l10n.hostOrganizerAgentsDidEventsGet,
      'attendance.get' => l10n.hostOrganizerAgentsDidAttendance,
      'people.search' => l10n.hostOrganizerAgentsDidPeopleSearch,
      'people.get' => l10n.hostOrganizerAgentsDidPeopleGet,
      'people.export' => l10n.hostOrganizerAgentsDidPeopleExport,
      'forms.list' => l10n.hostOrganizerAgentsDidFormsList,
      'forms.responses' => l10n.hostOrganizerAgentsDidFormResponses,
      'forms.export' => l10n.hostOrganizerAgentsDidFormsExport,
      'money.summary' => l10n.hostOrganizerAgentsDidMoney,
      'billing.get' => l10n.hostOrganizerAgentsDidBilling,
      'groups.answers' => l10n.hostOrganizerAgentsDidGroupsAnswers,
      'groups.sort-answers' => l10n.hostOrganizerAgentsDidGroupsSort,
      _ => l10n.hostOrganizerAgentsDidOther,
    };

String organizerAgentOutcomeLabel(
  AppLocalizations l10n,
  AgentActivityOutcome outcome,
) => switch (outcome) {
  AgentActivityOutcome.done => l10n.sharedStatusDone,
  AgentActivityOutcome.previewed => l10n.hostOrganizerAgentsOutcomePreviewed,
  AgentActivityOutcome.saved => l10n.hostOrganizerAgentsOutcomeSaved,
  AgentActivityOutcome.refused => l10n.hostOrganizerAgentsOutcomeRefused,
  AgentActivityOutcome.failed => l10n.hostOrganizerAgentsOutcomeFailed,
  AgentActivityOutcome.asked => l10n.hostOrganizerAgentsOutcomeAsked,
  AgentActivityOutcome.approved => l10n.hostOrganizerAgentsOutcomeApproved,
  AgentActivityOutcome.declined => l10n.hostOrganizerAgentsOutcomeDeclined,
};

import 'package:catch_host_app/live/assistance/event_assistance_help_copy.dart';
import 'package:catch_host_app/live/assistance/event_assistance_queue_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case.dart';
import 'package:catch_live/domain/event_assistance_case_managers.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';

typedef EventAssistanceHelpItem = ({
  String id,
  String? displayName,
  AssistanceCaseCategory category,
  int receivedAt,
  AssistanceCaseAssignment? assignment,
  AssistanceCaseResolutionOutcome? resolution,
  bool sourceChanged,
});

EventAssistanceHelpItem liveHelpItem(AssistanceHostCase row) => (
  id: row.scope.caseId,
  displayName: row.displayName,
  category: row.category,
  receivedAt: row.receivedAt,
  assignment: switch (row) {
    AssistanceOpenHostCase(:final assignment) ||
    AssistanceClosedHostCase(:final assignment) => assignment,
    _ => null,
  },
  resolution: row is AssistanceClosedHostCase ? row.resolution.outcome : null,
  sourceChanged: row is AssistanceStaleHostCase,
);

/// One page of requests for help.
class EventAssistanceHelpQueueSection extends StatelessWidget {
  const EventAssistanceHelpQueueSection({
    super.key,
    required this.items,
    required this.status,
    required this.onReview,
    this.options,
    this.onPrevious,
    this.onNext,
    this.note,
  });
  final List<EventAssistanceHelpItem> items;
  final AssistanceCaseStatus status;
  final AssistanceCaseManagerOptions? options;
  final ValueChanged<String> onReview;
  final VoidCallback? onPrevious, onNext;
  final String? note;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchSection(
      note: note,
      empty: status == AssistanceCaseStatus.open
          ? l10n.eventAssistanceHelpEmptyOpen
          : l10n.eventAssistanceHelpEmptyHandled,
      footer: onPrevious == null && onNext == null
          ? null
          : EventAssistancePagerSection(
              previousLabel: l10n.eventAssistanceHelpPrevious,
              nextLabel: l10n.eventAssistanceHelpNext,
              onPrevious: onPrevious,
              onNext: onNext,
            ),
      children: [
        for (final row in items)
          CatchPersonRow(
            key: ValueKey('help.request.${row.id}'),
            name: row.displayName,
            support: _about(l10n, row),
            badge: switch (row.resolution) {
              null => null,
              final outcome => CatchIndexRowBadge(
                label: helpResolutionLabel(l10n, outcome),
                tone: outcome == AssistanceCaseResolutionOutcome.resolved
                    ? CatchBadgeTone.success
                    : CatchBadgeTone.neutral,
              ),
            },
            onTap: () => onReview(row.id),
          ),
      ],
    );
  }

  /// What they need and who is on it, since when, and why a host can only read
  /// the request.
  String _about(AppLocalizations l10n, EventAssistanceHelpItem row) {
    final need = helpCategoryLabel(l10n, row.category);
    final owner = row.resolution == null ? row.assignment : null;
    return [
      if (row.displayName == null) l10n.eventAssistanceHelpUnknownGuest,
      if (owner == null)
        need
      else
        '$need · ${helpAssignmentLabel(l10n, owner, options)}',
      helpReceivedLabel(l10n, row.receivedAt),
      if (row.assignment == null)
        row.sourceChanged
            ? l10n.eventAssistanceHelpSourceChanged
            : l10n.eventAssistanceHelpLegacy,
    ].join('\n');
  }
}

/// What still needs help, or what has been dealt with.
class EventAssistanceHelpStatusField extends StatelessWidget {
  const EventAssistanceHelpStatusField({
    super.key,
    required this.status,
    required this.onStatus,
  });
  final AssistanceCaseStatus status;
  final ValueChanged<AssistanceCaseStatus> onStatus;
  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return CatchPageTabBar<AssistanceCaseStatus>.segmented(
      key: const ValueKey('help.status'),
      label: l10n.eventAssistanceHelpTitle,
      selected: status,
      onChanged: onStatus,
      options: [
        CatchOption(
          value: AssistanceCaseStatus.open,
          label: l10n.eventAssistanceHelpOpen,
        ),
        CatchOption(
          value: AssistanceCaseStatus.resolved,
          label: l10n.eventAssistanceHelpHandled,
        ),
      ],
    );
  }
}

import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart'
    show
        EventAssistanceHelpItem,
        EventAssistanceHelpQueueSection,
        EventAssistanceHelpStatusFilter;
import 'package:catch_host_app/live/assistance/event_assistance_queue_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_help_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_help.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_rehearsal_help_requests.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

EventAssistanceHelpItem practiceHelpItem(RehearsalHelpCase row) => (
  id: row.caseId,
  displayName: row.displayName,
  category: row.category,
  receivedAt: row.receivedAt,
  assignment: row.assignment,
  resolution: row is RehearsalClosedHelpCase ? row.resolution.outcome : null,
  sourceChanged: false,
);

class EventRehearsalHelpQueueSheet extends ConsumerStatefulWidget {
  const EventRehearsalHelpQueueSheet({
    super.key,
    required this.sessionId,
    this.practiceOperatorId,
  });
  final String sessionId;
  final String? practiceOperatorId;
  @override
  ConsumerState<EventRehearsalHelpQueueSheet> createState() =>
      _EventRehearsalHelpQueueSheetState();
}

class _EventRehearsalHelpQueueSheetState
    extends ConsumerState<EventRehearsalHelpQueueSheet> {
  AssistanceCaseStatus _status = AssistanceCaseStatus.open;
  int _page = 0;
  @override
  Widget build(BuildContext context) {
    final provider = eventRehearsalAssistanceProvider(
      widget.sessionId,
      practiceOperatorId: widget.practiceOperatorId,
    );
    final pending = ref
        .watch(eventRehearsalPendingHelpProvider)
        .where((s) => s.sessionId == widget.sessionId);
    void review(RehearsalHelpScope scope) => showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventRehearsalHelpSheet(
        scope: scope,
        practiceOperatorId: widget.practiceOperatorId,
      ),
    );
    return EventAssistanceQueueSheet<RehearsalAssistanceReview>(
      title: context.l10n.eventAssistanceHelpTitle,
      subtitle: context.l10n.eventAssistanceHelpBody,
      pending: [
        for (final scope in pending)
          CatchTaskRow(
            key: ValueKey('help.pending.${scope.caseId}'),
            title: context.l10n.eventAssistanceHelpPending,
            support: context.l10n.eventAssistanceHelpPendingBody,
            tone: CatchIndexRowTone.warning,
            onTap: () => review(scope),
          ),
      ],
      filter: EventAssistanceHelpStatusFilter(
        status: _status,
        onStatus: (status) => setState(() {
          _status = status;
          _page = 0;
        }),
      ),
      value: ref.watch(provider),
      onReload: () => ref.read(provider.notifier).reload(),
      builder: (context, session) {
        final queue = session.snapshot.helpRequests;
        if (queue == null) {
          return CatchText(
            context.l10n.eventAssistanceHelpMissing,
            variant: CatchTextVariant.bodySmall,
            tone: CatchTextTone.secondary,
          );
        }
        final rows =
            queue.cases
                .where(
                  (r) => _status == AssistanceCaseStatus.open
                      ? r is RehearsalOpenHelpCase
                      : r is RehearsalClosedHelpCase,
                )
                .toList()
              ..sort((a, b) => a.caseId.compareTo(b.caseId));
        final page = _page.clamp(0, rows.isEmpty ? 0 : (rows.length - 1) ~/ 50);
        final visible = rows.skip(page * 50).take(50).toList();
        return EventAssistanceHelpQueueSection(
          items: visible.map(practiceHelpItem).toList(),
          options: queue.managerOptions,
          status: _status,
          note: queue.untrackedActorIds.isEmpty
              ? null
              : context.l10n.eventAssistanceHelpPracticeUnknown,
          onReview: (id) => review(
            rehearsalHelpScope(
              session.snapshot,
              visible.singleWhere((r) => r.caseId == id),
            ),
          ),
          onPrevious: page == 0 ? null : () => setState(() => _page = page - 1),
          onNext: rows.length <= (page + 1) * 50
              ? null
              : () => setState(() => _page = page + 1),
        );
      },
    );
  }
}

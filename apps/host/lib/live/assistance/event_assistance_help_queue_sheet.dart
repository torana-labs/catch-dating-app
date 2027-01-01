import 'package:catch_host_app/live/assistance/event_assistance_cases_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_cases.dart';
import 'package:catch_host_app/live/assistance/event_assistance_queue_sheet.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventAssistanceHelpQueueSheet extends ConsumerStatefulWidget {
  const EventAssistanceHelpQueueSheet({
    super.key,
    required this.organizerId,
    required this.eventId,
  });
  final String organizerId, eventId;
  @override
  ConsumerState<EventAssistanceHelpQueueSheet> createState() =>
      _EventAssistanceHelpQueueSheetState();
}

class _EventAssistanceHelpQueueSheetState
    extends ConsumerState<EventAssistanceHelpQueueSheet> {
  AssistanceCaseStatus _status = AssistanceCaseStatus.open;
  final _cursors = <String?>[null];
  @override
  Widget build(BuildContext context) {
    final query = EventAssistanceCaseQuery(
      organizerId: widget.organizerId,
      eventId: widget.eventId,
      status: _status,
      cursor: _cursors.last,
    );
    final provider = eventAssistanceCasesProvider(query);
    final pending = ref
        .watch(eventAssistancePendingCasesProvider)
        .where(
          (s) =>
              s.organizerId == widget.organizerId &&
              s.eventId == widget.eventId,
        );
    void review(EventAssistanceCaseScope scope) => showCatchBottomSheet<void>(
      context: context,
      builder: (_) => EventAssistanceHelpSheet(scope: scope, query: query),
    );
    return EventAssistanceQueueSheet<EventAssistanceCasesSession>(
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
        onStatus: (status) {
          if (_status == status) return;
          setState(() {
            _status = status;
            _cursors
              ..clear()
              ..add(null);
          });
        },
      ),
      value: ref.watch(provider),
      onReload: () => ref.read(provider.notifier).reload(),
      builder: (_, session) => EventAssistanceHelpQueueSection(
        items: session.page.cases.map(liveHelpItem).toList(),
        options: session.page.managerOptions,
        status: _status,
        onReview: (id) => review(query.scopeFor(id)),
        onPrevious: _cursors.length < 2
            ? null
            : () {
                if (_status != query.status || _cursors.last != query.cursor) {
                  return;
                }
                setState(() => _cursors.removeLast());
              },
        onNext: session.page.nextCursor == null
            ? null
            : () {
                if (_status != query.status || _cursors.last != query.cursor) {
                  return;
                }
                setState(() => _cursors.add(session.page.nextCursor));
              },
      ),
    );
  }
}

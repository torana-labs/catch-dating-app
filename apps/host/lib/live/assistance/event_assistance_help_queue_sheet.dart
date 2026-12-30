import 'package:catch_host_app/live/assistance/event_assistance_cases_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_cases.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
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
    final start = _cursors.last;
    // A page with more behind it is always full, so an empty one is the end.
    final query = EventAssistanceCaseQuery(
      organizerId: widget.organizerId,
      eventId: widget.eventId,
      status: _status,
      cursor: start,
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
    void reload() => ref.read(provider.notifier).reload();
    void choose(AssistanceCaseStatus status) {
      if (_status == status) return;
      setState(() {
        _status = status;
        _cursors
          ..clear()
          ..add(null);
      });
    }

    final previous = _cursors.length < 2
        ? null
        : () {
            if (_status != query.status || _cursors.last != start) return;
            setState(() => _cursors.removeLast());
          };
    return CatchSheet.standard(
      title: context.l10n.eventAssistanceHelpTitle,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (CatchFilled.of([...pending]) case final pending?) ...[
            CatchSection(
              children: [
                for (final scope in pending)
                  CatchIndexRow(
                    key: ValueKey('help.pending.${scope.caseId}'),
                    icon: CatchIcons.refresh,
                    title: context.l10n.eventAssistanceHelpPending,
                    subtitle: context.l10n.eventAssistanceHelpPendingBody,
                    end: const CatchRowEnd.opens(),
                    onTap: () => review(scope),
                  ),
              ],
            ),
            const SizedBox(height: CatchGaps.section),
          ],
          CatchAsyncBoundary<EventAssistanceCasesSession>(
            value: ref.watch(provider),
            initialLoadTimeout: null,
            onRetry: reload,
            // Open and Handled stay while a list loads or after it failed.
            loadingBuilder: (_) => EventAssistanceHelpQueueSection(
              items: const [],
              loading: true,
              status: _status,
              onStatus: choose,
              onReview: (_) {},
              onReload: reload,
              onPrevious: previous,
            ),
            errorBuilder: (_, error, _, _) => EventAssistanceHelpQueueSection(
              items: const [],
              error: error,
              status: _status,
              onStatus: choose,
              onReview: (_) {},
              onReload: reload,
              onPrevious: previous,
            ),
            builder: (_, session) => EventAssistanceHelpQueueSection(
              items: session.page.cases.map(liveHelpItem).toList(),
              options: session.page.managerOptions,
              status: _status,
              onStatus: choose,
              onReview: (id) => review(query.scopeFor(id)),
              onReload: reload,
              onPrevious: previous,
              onNext: session.page.nextCursor == null
                  ? null
                  : () {
                      if (_status != query.status || _cursors.last != start) {
                        return;
                      }
                      setState(() => _cursors.add(session.page.nextCursor));
                    },
            ),
          ),
        ],
      ),
    );
  }
}

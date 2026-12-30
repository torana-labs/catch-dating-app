import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_history_section.dart'
    show EventAssistanceDepartureHistorySection;
import 'package:catch_host_app/live/rehearsal/event_rehearsal_checkpoint_sheet.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_movement_view_model.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_live/domain/event_assistance_observation.dart';
import 'package:catch_live/domain/event_rehearsal_movement.dart';
import 'package:catch_platform/riverpod_ui/catch_async_boundary.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/catch_localized_error_state.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class EventRehearsalDepartureHistorySheet extends ConsumerStatefulWidget {
  const EventRehearsalDepartureHistorySheet({
    super.key,
    required this.selection,
  });
  final RehearsalMovementSelection selection;
  @override
  ConsumerState<EventRehearsalDepartureHistorySheet> createState() =>
      _EventRehearsalDepartureHistorySheetState();
}

class _EventRehearsalDepartureHistorySheetState
    extends ConsumerState<EventRehearsalDepartureHistorySheet> {
  AuthenticatedSession? _account;
  final _cursors = <int>[];
  @override
  Widget build(BuildContext context) {
    final account = catchAsyncStateFromAsyncValue(
      ref.watch(authenticatedSessionProvider),
    ).value;
    if (!identical(account, _account)) {
      _account = account;
      _cursors.clear();
    }
    RehearsalMovementSelection before(int? revision) =>
        RehearsalMovementSelection(
          scope: widget.selection.scope,
          beforeRevision: revision,
          practiceOperatorId: widget.selection.practiceOperatorId,
        );
    var selection = before(_cursors.lastOrNull);
    var read = ref.watch(eventRehearsalMovementProvider(selection));
    // An empty page with more behind it says nothing: read on to the next.
    final passed = <int>{};
    while (true) {
      final page = catchAsyncStateFromAsyncValue(read).value?.snapshot;
      final next = page?.nextBeforeRevision;
      if (page == null ||
          next == null ||
          page.history.any((r) => r.rosterSize != null) ||
          !passed.add(next)) {
        break;
      }
      selection = before(next);
      read = ref.watch(eventRehearsalMovementProvider(selection));
    }
    final query = eventRehearsalMovementProvider(selection);
    return CatchSheet.standard(
      title: context.l10n.eventAssistanceHistoryTitle,
      badge: context.l10n.hostEventRehearsalBadge,
      badgeTone: CatchBadgeTone.danger,
      child: CatchAsyncBoundary<RehearsalMovementPage>(
        value: read,
        initialLoadTimeout: null,
        onRetry: () => ref.read(query.notifier).reload(),
        loadingBuilder: (_) => const CatchSection.loading(rows: 3),
        errorBuilder: (_, error, _, retry) => CatchLocalizedErrorState(
          error,
          title: context.l10n.loadFailedDepartures,
          onRetry: retry,
          actions: [
            if (_cursors.isNotEmpty)
              CatchButton(
                label: context.l10n.eventAssistanceHistoryNewer,
                variant: CatchButtonVariant.quiet,
                onPressed: () => setState(() => _cursors.removeLast()),
              ),
          ],
        ),
        builder: (_, review) {
          final page = review.snapshot;
          return EventAssistanceDepartureHistorySection(
            items: [
              for (final r in page.history)
                if (r.rosterSize != null)
                  (
                    revision: r.revision,
                    confirmedAt: r.confirmedAt,
                    title: page.destinations
                        .where((d) => d.target == r.destination)
                        .firstOrNull
                        ?.label,
                    rosterSize: r.rosterSize!,
                    reportRevision: r.reportRevision,
                    accountedForCount: r.accountedForCount,
                    hasCheckpoint: r.destination is! AssistanceFixedPlace,
                  ),
            ],
            contextMessage: page.groups
                .firstWhere((g) => g.groupId == page.scope.groupId)
                .label,
            onEarlier: page.nextBeforeRevision == null
                ? null
                : () => setState(() => _cursors.add(page.nextBeforeRevision!)),
            onNewer: _cursors.isEmpty
                ? null
                : () => setState(() => _cursors.removeLast()),
            onReload: () => ref.read(query.notifier).reload(),
            onCheckpoint: (revision) async {
              final target = RehearsalMovementSelection(
                scope: page.scope,
                progressRevision: revision,
                practiceOperatorId: selection.practiceOperatorId,
              );
              final detail = eventRehearsalMovementProvider(target);
              if (ref.read(detail.exists)) ref.read(detail.notifier).reload();
              await showCatchBottomSheet<void>(
                context: context,
                builder: (_) =>
                    EventRehearsalCheckpointSheet(selection: target),
              );
              if (mounted) ref.read(query.notifier).reload();
            },
          );
        },
      ),
    );
  }
}

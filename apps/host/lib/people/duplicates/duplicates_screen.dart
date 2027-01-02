import 'dart:async';

import 'package:catch_audience/domain/crm/host_contact_merge.dart';
import 'package:catch_host_app/people/duplicates/duplicates_body.dart';
import 'package:catch_host_app/people/duplicates/duplicates_controller.dart';
import 'package:catch_host_app/people/duplicates/duplicates_state.dart';
import 'package:catch_host_app/people/duplicates/widgets/merge_confirm_sheet.dart';
import 'package:catch_host_app/people/people_sheet_saving.dart';
import 'package:catch_l10n/l10n.dart';
import 'package:catch_platform/errors/app_error_message.dart';
import 'package:catch_platform/errors/write_outcome.dart';
import 'package:catch_platform/riverpod_ui/catch_notice_feedback.dart';
import 'package:catch_platform/riverpod_ui/mutation_error_util.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/experimental/mutation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Possible duplicates: the pairs the server's review found, with the
/// evidence for each, and the pairs marked as different people.
///
/// It watches [hostDuplicatesControllerProvider], keeps the view and the
/// pairs a command runs on, and turns the body's callbacks into the merge
/// commands. Merge asks which record stays in [HostMergeConfirmSheet] and
/// offers Undo afterwards; every command reads the review again, and the
/// people it names update through their own listeners.
class HostPeopleDuplicatesScreen extends ConsumerStatefulWidget {
  const HostPeopleDuplicatesScreen({super.key, required this.organizerId});

  final String organizerId;

  @override
  ConsumerState<HostPeopleDuplicatesScreen> createState() =>
      _HostPeopleDuplicatesScreenState();
}

class _HostPeopleDuplicatesScreenState
    extends ConsumerState<HostPeopleDuplicatesScreen> {
  HostDuplicatesFilter _view = HostDuplicatesFilter.open;

  /// The last decision about each pair, until it went through.
  final _attempts = <String, HostDuplicateAttempt>{};

  /// The merge whose Undo was pressed last.
  String? _undoing;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final organizerId = widget.organizerId;
    final state = ref.watch(
      hostDuplicatesControllerProvider(organizerId, _view),
    );
    return CatchRoot(
      child: CatchScreen(
        key: const ValueKey<String>('host-people-duplicates-screen'),
        topBar: CatchTopBar(
          variant: CatchTopBarVariant.tool,
          title: l10n.hostPeopleDuplicatesTitle,
          kicker: l10n.hostPeopleTitle,
          back: CatchTopBarBack(label: l10n.hostPeopleBackToPeople),
        ),
        body: HostPeopleDuplicatesBody(
          state: state,
          attempts: _attempts,
          undoError: switch (_undoing) {
            final receipt? => failedMutationError(
              ref.watch(HostDuplicateCommands.undoMutation(receipt)),
            ),
            null => null,
          },
          onView: (view) => setState(() {
            _view = view;
            _attempts.removeWhere((_, attempt) => attempt.error != null);
          }),
          onDecide: (pair, decision) => unawaited(switch (decision) {
            HostDuplicateDecision.merge => _merge(pair),
            HostDuplicateDecision.different => _run(
              pair,
              decision,
              HostDuplicateCommands.differentMutation,
              (commands) =>
                  commands.markDifferent(organizerId: organizerId, pair: pair),
              l10n.hostPeopleDuplicatesMarkedNotice,
            ),
            HostDuplicateDecision.reopen => _run(
              pair,
              decision,
              HostDuplicateCommands.reopenMutation,
              (commands) =>
                  commands.reopen(organizerId: organizerId, pair: pair),
              l10n.hostPeopleDuplicatesReopenedNotice,
            ),
          }),
          onLoadMore: () => ref
              .read(hostDuplicateReviewPagesProvider(organizerId).notifier)
              .loadMore(),
          onRetry: () => ref
              .read(hostDuplicatesReadActionsProvider)
              .retryHostDuplicates(organizerId),
        ),
      ),
    );
  }

  Future<void> _merge(HostContactMergeCandidate pair) async {
    final survivorId = await showCatchBottomSheet<String>(
      context: context,
      builder: (_) => HostMergeConfirmSheet(pair: pair),
    );
    if (survivorId == null || !mounted) return;
    final survivor = pair.contacts.firstWhere(
      (contact) => contact.contactId == survivorId,
    );
    await _command(
      pair,
      HostDuplicateDecision.merge,
      HostDuplicateCommands.mergeMutation,
      (commands) => commands.merge(
        organizerId: widget.organizerId,
        pair: pair,
        survivorContactId: survivorId,
      ),
      onDone: (receipt) {
        final l10n = context.l10n;
        showCatchNotice(
          context,
          l10n.hostPeopleMergedNotice(name: survivor.displayName),
          tone: CatchNoticeTone.success,
          actionLabel: l10n.hostPeopleMergeUndoAction,
          onAction: () {
            // The person page keeps Undo merge once this page is closed.
            if (!mounted) return;
            setState(() => _undoing = receipt.receiptId);
            unawaited(
              undoHostMerge(
                context,
                organizerId: widget.organizerId,
                mergeReceiptId: receipt.receiptId,
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _run(
    HostContactMergeCandidate pair,
    HostDuplicateDecision decision,
    Mutation<void> mutation,
    Future<void> Function(HostDuplicateCommands commands) command,
    String done,
  ) => _command(
    pair,
    decision,
    mutation,
    command,
    onDone: (_) => showCatchNotice(context, done),
  );

  /// Runs one command on [pair], reads the review again and calls [onDone]
  /// with its result. A failure shows over the pair's buttons.
  Future<void> _command<T>(
    HostContactMergeCandidate pair,
    HostDuplicateDecision decision,
    Mutation<T> mutation,
    Future<T> Function(HostDuplicateCommands commands) command, {
    required ValueChanged<T> onDone,
  }) async {
    final pairId = pair.candidateId;
    if (_attempts[pairId] case final running? when running.error == null) {
      return;
    }
    setState(() => _attempts[pairId] = (decision: decision, error: null));
    try {
      // provider-graph: ownership-widget-async-callback:_HostPeopleDuplicatesScreenState._command:await:command watch CAT156 -- Each merge command runs through its HostDuplicateCommands mutation, which owns pending and error (listened to above); the widget keeps only which pair the running command acts on, for that card's spinner. Move the pair id into the mutation state in the CAT156 migration.
      final result = await mutation.run(
        ref,
        (tx) => command(tx.get(hostDuplicateCommandsProvider)),
      );
      if (!mounted) return;
      setState(() => _attempts.remove(pairId));
      onDone(result);
    } on Object catch (error) {
      if (!mounted) return;
      setState(
        () => _attempts[pairId] = (
          decision: decision,
          error: writeFailure(error),
        ),
      );
    }
  }
}

/// Asks before undoing one merge into a person, then undoes it.
Future<void> confirmUndoHostMerge(
  BuildContext context, {
  required String organizerId,
  required HostActiveContactMerge merge,
}) async {
  final l10n = context.l10n;
  final confirmed = await showCatchConfirmDialog(
    context: context,
    title: l10n.hostPeopleUndoMergeTitle,
    message: l10n.hostPeopleUndoMergeBody(name: merge.sourceDisplayName),
    confirmLabel: l10n.hostPeopleUndoMerge,
  );
  if (confirmed != true || !context.mounted) return;
  await undoHostMerge(
    context,
    organizerId: organizerId,
    mergeReceiptId: merge.mergeReceiptId,
  );
}

/// Undoes one merge: the existing unmerge command on its receipt. The review
/// and the person pages follow their listeners.
Future<void> undoHostMerge(
  BuildContext context, {
  required String organizerId,
  required String mergeReceiptId,
}) async {
  // Captured before any await: the screen may close while the write runs.
  final container = ProviderScope.containerOf(context, listen: false);
  final root = Navigator.of(context, rootNavigator: true);
  final done = context.l10n.hostPeopleUndoneNotice;
  try {
    await HostDuplicateCommands.undoMutation(mergeReceiptId).run(
      container,
      (tx) => tx
          .get(hostDuplicateCommandsProvider)
          .undo(organizerId: organizerId, mergeReceiptId: mergeReceiptId),
    );
    if (!root.mounted) return;
    showCatchNotice(root.context, done, tone: CatchNoticeTone.success);
  } on Object catch (error) {
    // The page it was pressed on says why, from the mutation.
    if (!context.mounted) {
      sayHostPeopleFailure(root, error, AppErrorContext.organizer);
    }
  }
}

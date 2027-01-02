import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_duty_reads.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_checkpoint_repository.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_assistance_checkpoint_change.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_checkpoint_controller.g.dart';

typedef CheckpointEditorState =
    LiveDecisionState<
      EventAssistanceCheckpointSession,
      EventAssistanceCheckpointChange,
      EventAssistanceCheckpointResult
    >;
typedef CheckpointForm =
    LiveDecisionForm<
      EventAssistanceCheckpointSession,
      EventAssistanceCheckpointChange,
      EventAssistanceCheckpointResult
    >;

/// One recorded departure owns one pending checkpoint report across review
/// refresh and sheet closure.
@riverpod
class EventAssistanceCheckpointController
    extends _$EventAssistanceCheckpointController
    with LiveDecisions {
  @override
  CheckpointEditorState build(EventAssistanceCheckpointScope scope) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: checkpointSessionChanged,
    other: 'Choose the reviewed checkpoint departure.',
    stale: 'Reload the current checkpoint arrivals.',
    nothingChosen: 'Review a checkpoint report before continuing.',
    nothingToRetry: 'There is no checkpoint report to retry.',
  );

  @override
  bool belongs(EventAssistanceCheckpointSession review) =>
      review.view.scope == scope;

  @override
  AsyncValue<Object?> readOf(EventAssistanceCheckpointSession review) =>
      ref.read(eventAssistanceCheckpointProvider(scope));

  @override
  Future<EventAssistanceCheckpointResult> send(
    EventAssistanceCheckpointChange change,
  ) => ref.read(eventAssistanceCheckpointRepositoryProvider).apply(change);

  @override
  void checkResult(
    EventAssistanceCheckpointSession review,
    EventAssistanceCheckpointChange change,
    EventAssistanceCheckpointResult result,
  ) => change.requireResult(result);

  @override
  void readAgain(EventAssistanceCheckpointSession review) =>
      ref.read(eventAssistanceCheckpointProvider(scope).notifier).reload();

  @override
  void afterSave(
    EventAssistanceCheckpointSession review,
    EventAssistanceCheckpointChange change,
  ) => refreshGroupDuty(ref, change.snapshot.scope.group);

  void select(AssistanceCheckpointObservation? decision) => stage(
    (review) => decision == null
        ? null
        : EventAssistanceCheckpointChange(
            snapshot: review.view,
            decision: decision,
            actorUid: review.account.uid,
            operationId: newLiveWriteId('checkpoint:'),
          ),
  );
}

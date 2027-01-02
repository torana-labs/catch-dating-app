import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_request_provider.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_checkpoint_repository.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_assistance_checkpoint_request.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_checkpoint_request_controller.g.dart';

typedef CheckpointRequestEditorState =
    LiveDecisionState<
      EventAssistanceCheckpointRequestSession,
      EventAssistanceCheckpointRequestChange,
      EventAssistanceCheckpointResult
    >;
typedef CheckpointRequestForm =
    LiveDecisionForm<
      EventAssistanceCheckpointRequestSession,
      EventAssistanceCheckpointRequestChange,
      EventAssistanceCheckpointResult
    >;

/// One departure owns one pending request action across review refresh and sheet
/// closure.
@riverpod
class EventAssistanceCheckpointRequestController
    extends _$EventAssistanceCheckpointRequestController
    with LiveDecisions {
  @override
  CheckpointRequestEditorState build(EventAssistanceCheckpointScope scope) =>
      start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: checkpointRequestSessionChanged,
    other: 'Choose the reviewed checkpoint departure.',
    stale: 'Reload the current checkpoint request.',
    nothingChosen: 'Review a checkpoint request action before continuing.',
    nothingToRetry: 'There is no checkpoint request action to retry.',
  );

  @override
  bool belongs(EventAssistanceCheckpointRequestSession review) =>
      review.view.scope == scope;

  @override
  AsyncValue<Object?> readOf(EventAssistanceCheckpointRequestSession review) =>
      ref.read(eventAssistanceCheckpointRequestProvider(scope));

  @override
  Future<EventAssistanceCheckpointResult> send(
    EventAssistanceCheckpointRequestChange change,
  ) => ref
      .read(eventAssistanceCheckpointRepositoryProvider)
      .manageRequest(change);

  @override
  void checkResult(
    EventAssistanceCheckpointRequestSession review,
    EventAssistanceCheckpointRequestChange change,
    EventAssistanceCheckpointResult result,
  ) => change.requireResult(result);

  @override
  void readAgain(EventAssistanceCheckpointRequestSession review) => ref
      .read(eventAssistanceCheckpointRequestProvider(scope).notifier)
      .reload();

  void select(CheckpointRequestDecision? decision) => stage(
    (review) => decision == null
        ? null
        : EventAssistanceCheckpointRequestChange(
            review: review.view,
            decision: decision,
            operationId: newLiveWriteId('checkpoint-request:'),
          ),
  );
}

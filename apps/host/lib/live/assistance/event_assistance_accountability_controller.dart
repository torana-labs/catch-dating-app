import 'package:catch_host_app/live/assistance/event_assistance_accountability_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_duty_reads.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_accountability_repository.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_assistance_accountability_change.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_accountability_controller.g.dart';

typedef AccountabilityEditorState =
    LiveDecisionState<
      EventAssistanceAccountabilitySession,
      EventAssistanceAccountabilityChange,
      EventAssistanceAccountabilityResult
    >;
typedef AccountabilityForm =
    LiveDecisionForm<
      EventAssistanceAccountabilitySession,
      EventAssistanceAccountabilityChange,
      EventAssistanceAccountabilityResult
    >;

/// One guest owns one pending visit result across groups, checkpoints and sheet
/// closure: a review of another group or checkpoint cannot replace it.
@riverpod
class EventAssistanceAccountabilityController
    extends _$EventAssistanceAccountabilityController
    with LiveDecisions {
  @override
  AccountabilityEditorState build(EventAssistanceGuestScope guest) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: accountabilitySessionChanged,
    other: 'Choose the reviewed guest.',
    stale: 'Reload the current visit accountability.',
    nothingChosen: 'Review a visit result before continuing.',
    nothingToRetry: 'There is no visit result to retry.',
  );

  @override
  bool belongs(EventAssistanceAccountabilitySession review) =>
      review.view.scope.guest == guest;

  @override
  AsyncValue<Object?> readOf(EventAssistanceAccountabilitySession review) =>
      ref.read(eventAssistanceAccountabilityProvider(review.view.scope));

  @override
  Future<EventAssistanceAccountabilityResult> send(
    EventAssistanceAccountabilityChange change,
  ) => ref.read(eventAssistanceAccountabilityRepositoryProvider).apply(change);

  @override
  void checkResult(
    EventAssistanceAccountabilitySession review,
    EventAssistanceAccountabilityChange change,
    EventAssistanceAccountabilityResult result,
  ) => change.requireResult(result);

  @override
  void readAgain(EventAssistanceAccountabilitySession review) => ref
      .read(eventAssistanceAccountabilityProvider(review.view.scope).notifier)
      .reload();

  @override
  void afterSave(
    EventAssistanceAccountabilitySession review,
    EventAssistanceAccountabilityChange change,
  ) => refreshGroupDuty(ref, change.snapshot.scope.group);

  void select(AssistanceVisitDisposition? disposition) => stage(
    (review) => disposition == null
        ? null
        : EventAssistanceAccountabilityChange(
            snapshot: review.view,
            disposition: disposition,
            operationId: newLiveWriteId('accountability:'),
          ),
  );
}

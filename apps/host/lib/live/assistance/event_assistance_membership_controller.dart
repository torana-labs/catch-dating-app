import 'package:catch_host_app/live/assistance/event_assistance_membership_provider.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_membership_repository.dart';
import 'package:catch_live/domain/event_assistance_membership.dart';
import 'package:catch_live/domain/event_assistance_membership_change.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_membership_controller.g.dart';

typedef MembershipEditorState =
    LiveDecisionState<
      EventAssistanceMembershipSession,
      EventAssistanceMembershipChange,
      EventAssistanceMembershipResult
    >;
typedef MembershipForm =
    LiveDecisionForm<
      EventAssistanceMembershipSession,
      EventAssistanceMembershipChange,
      EventAssistanceMembershipResult
    >;

/// One guest owns one pending group decision across review refresh and closure.
@riverpod
class EventAssistanceMembershipController
    extends _$EventAssistanceMembershipController
    with LiveDecisions {
  @override
  MembershipEditorState build(EventAssistanceGuestScope scope) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: membershipSessionChanged,
    other: 'Choose the reviewed guest.',
    stale: 'Reload the current group membership.',
    nothingChosen: 'Review a group decision before continuing.',
    nothingToRetry: 'There is no group decision to retry.',
  );

  @override
  bool belongs(EventAssistanceMembershipSession review) =>
      review.view.scope == scope;

  @override
  ProviderBase<AsyncValue<Object?>> readOf(
    EventAssistanceMembershipSession review,
  ) => eventAssistanceMembershipProvider(scope);

  void open(EventAssistanceMembershipSession review) => openReview(review);

  @override
  Future<EventAssistanceMembershipResult> send(
    EventAssistanceMembershipChange change,
  ) => ref.read(eventAssistanceMembershipRepositoryProvider).apply(change);

  @override
  void checkResult(
    EventAssistanceMembershipSession review,
    EventAssistanceMembershipChange change,
    EventAssistanceMembershipResult result,
  ) => change.requireResult(result);

  @override
  void refreshReview(EventAssistanceMembershipSession review) =>
      ref.read(eventAssistanceMembershipProvider(scope).notifier).reload();

  @override
  void afterSave(
    EventAssistanceMembershipSession review,
    EventAssistanceMembershipChange change,
  ) => refreshReview(review);

  @override
  void afterRefusal(
    EventAssistanceMembershipSession review,
    EventAssistanceMembershipChange change,
  ) => refreshReview(review);

  void select(AssistanceMembershipDecision? decision) => stage(
    (review) => decision == null
        ? null
        : EventAssistanceMembershipChange(
            snapshot: review.view,
            decision: decision,
            actorUid: review.account.uid,
            operationId: newLiveWriteId('membership:'),
          ),
  );
}

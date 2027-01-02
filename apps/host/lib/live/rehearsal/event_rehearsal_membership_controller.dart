import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/rehearsal_decision.dart';
import 'package:catch_live/domain/event_assistance_membership_change.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_membership.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_membership_controller.g.dart';

final class RehearsalMembershipReview extends RehearsalRunReview {
  const RehearsalMembershipReview(super.session, this.membership);
  final RehearsalMembershipRow membership;
  @override
  bool get canDecide =>
      membership.availability == RehearsalMembershipAvailability.ready &&
      membership.facts.actions.isNotEmpty;

  @override
  bool get isInRun =>
      session.snapshot.membershipReviews?.rows.any(
        (row) => identical(row, membership),
      ) ??
      false;
}

typedef RehearsalMembershipEditorState =
    LiveDecisionState<
      RehearsalMembershipReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;
typedef RehearsalMembershipForm =
    LiveDecisionForm<
      RehearsalMembershipReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;

/// One synthetic guest owns one pending group decision across refresh and closure.
@riverpod
class EventRehearsalMembershipController
    extends _$EventRehearsalMembershipController
    with LiveDecisions, RehearsalDecisions, RehearsalCommands {
  @override
  RehearsalMembershipEditorState build(RehearsalMembershipScope scope) =>
      start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Choose the reviewed practice guest.',
    stale: 'Reload the current practice membership.',
    nothingChosen: 'Review a group decision before continuing.',
    nothingToRetry: 'There is no group decision to retry.',
  );

  @override
  bool belongs(RehearsalMembershipReview review) =>
      review.membership.scope == scope &&
      review.membership.hostUid == review.account.uid;

  @override
  bool get endsWhenStale => true;

  void open(
    RehearsalAssistanceReview session,
    RehearsalMembershipRow membership,
  ) => openReview(RehearsalMembershipReview(session, membership));

  void select(AssistanceMembershipDecision? decision) => stage(
    (review) => decision == null
        ? null
        : RehearsalAssistanceChange(
            snapshot: review.snapshot,
            command: RehearsalTransferGroup(
              snapshot: review.membership,
              decision: decision,
            ),
            clientActionId: newLiveWriteId('membership_'),
          ),
  );
}

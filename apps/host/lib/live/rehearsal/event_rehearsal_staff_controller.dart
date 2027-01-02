import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/rehearsal_decision.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_assistance_group_staff_change.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_staff_change.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_staff_controller.g.dart';

/// The practice staff, with the name the host is typing.
final class RehearsalStaffReviewed extends RehearsalRunReview {
  const RehearsalStaffReviewed(super.session, {this.draftName});
  final String? draftName;
}

typedef RehearsalStaffEditorState =
    LiveDecisionState<
      RehearsalStaffReviewed,
      RehearsalStaffChange,
      EventRehearsalBootstrap
    >;
typedef RehearsalStaffForm =
    LiveDecisionForm<
      RehearsalStaffReviewed,
      RehearsalStaffChange,
      EventRehearsalBootstrap
    >;

/// One rehearsal owns one unresolved staff edit, including new synthetic staff.
/// Refresh, dismissal and a different selection cannot replace its frozen request.
@riverpod
class EventRehearsalStaffController extends _$EventRehearsalStaffController
    with LiveDecisions, RehearsalDecisions {
  @override
  RehearsalStaffEditorState build(String sessionId) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Review practice staff as the rehearsal Host.',
    stale: 'Reload the current group staff.',
    nothingChosen: 'Review a group decision before continuing.',
    nothingToRetry: 'There is no group decision to retry.',
  );

  @override
  bool belongs(RehearsalStaffReviewed review) =>
      review.snapshot.session.id == sessionId &&
      review.snapshot.staffReview?.isManager == true &&
      review.snapshot.staffReview?.hostUid == review.account.uid;

  @override
  Future<EventRehearsalBootstrap> send(RehearsalStaffChange change) =>
      ref.read(eventRehearsalRepositoryProvider).applyStaff(change);

  @override
  void checkResult(
    RehearsalStaffReviewed review,
    RehearsalStaffChange change,
    EventRehearsalBootstrap result,
  ) => change.requireResult(result);

  void open(RehearsalAssistanceReview session) =>
      openReview(RehearsalStaffReviewed(session));

  /// Start with the existing duty or the first configured group and event end.
  /// Configuration is optional; a pending save always takes precedence.
  void configure(
    RehearsalAssistanceReview review, {
    required String defaultName,
    String? operatorId,
    String? groupId,
  }) {
    open(review);
    if (isBusy) return;
    final staff = review.snapshot.staffReview!;
    final operator = staff.operators[operatorId];
    final proposedGroup =
        groupId ??
        operator?.duties.keys.firstOrNull ??
        staff.groups.keys.where((id) => id != 'event:whole').firstOrNull ??
        'event:whole';
    final group = staff.groups.containsKey(proposedGroup)
        ? proposedGroup
        : staff.groups.keys.where((id) => id != 'event:whole').firstOrNull ??
              'event:whole';
    final previous = operator?.duties[group];
    final duties = staff.groups[group]?.availableDuties;
    final duty = duties?.contains(previous?.duty) == true
        ? previous!.duty
        : duties?.contains(AssistanceGroupDuty.pacer) == true
        ? AssistanceGroupDuty.pacer
        : AssistanceGroupDuty.lead;
    final end =
        staff.session.virtualStartedAt!.millisecondsSinceEpoch +
        staff.session.setup.durationMinutes * 60000;
    select(
      operatorId: operatorId ?? newLiveWriteId('practice-staff:'),
      displayName: operator?.displayName ?? defaultName,
      groupId: group,
      decision: AssistanceAssignGroupDuty(
        duty: duty,
        expiresAt: previous != null && previous.expiresAt > staff.serverTime
            ? previous.expiresAt
            : end,
      ),
    );
  }

  /// A name that cannot be saved stays in the form, beside the last change.
  void select({
    required String operatorId,
    required String displayName,
    required String groupId,
    required AssistanceGroupStaffDecision? decision,
  }) {
    final form = openForm;
    if (form == null) return;
    stage(
      (review) => decision == null
          ? null
          : RehearsalStaffChange(
              snapshot: review.snapshot.staffReview!,
              operatorId: operatorId,
              displayName: displayName,
              groupId: groupId,
              decision: decision,
              clientActionId: newLiveWriteId('practice_staff_'),
            ),
      review: RehearsalStaffReviewed(
        form.review.session,
        draftName: displayName,
      ),
      otherwise: form.change,
    );
  }
}

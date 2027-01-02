import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/rehearsal_decision.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_settings_change.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_settings_controller.g.dart';

/// The practice settings as one form shows them: a group's rule, or the
/// automation of the whole run when [groupId] is null.
final class RehearsalSettingsReviewed extends RehearsalRunReview {
  const RehearsalSettingsReviewed(super.session, this.groupId);
  final String? groupId;
  @override
  bool get isInRun => session.snapshot.settingsReview != null;
  @override
  bool get canDecide => session.snapshot.settingsReview?.canConfigure ?? false;
}

typedef RehearsalSettingsEditorState =
    LiveDecisionState<
      RehearsalSettingsReviewed,
      RehearsalSettingsChange,
      EventRehearsalBootstrap
    >;
typedef RehearsalSettingsForm =
    LiveDecisionForm<
      RehearsalSettingsReviewed,
      RehearsalSettingsChange,
      EventRehearsalBootstrap
    >;

/// One rehearsal owns one unresolved event rule or simulated runtime decision.
/// Refresh, dismissal and a different selection cannot replace its frozen request.
@riverpod
class EventRehearsalSettingsController
    extends _$EventRehearsalSettingsController
    with LiveDecisions, RehearsalDecisions {
  @override
  RehearsalSettingsEditorState build(String sessionId) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Review settings as the rehearsal Host.',
    stale: 'Reload the current practice settings.',
    nothingChosen: 'Review a settings decision before continuing.',
    nothingToRetry: 'There is no settings decision to retry.',
  );

  @override
  bool belongs(RehearsalSettingsReviewed review) =>
      review.snapshot.session.id == sessionId &&
      review.snapshot.staffReview?.isManager == true &&
      review.snapshot.staffReview?.hostUid == review.account.uid;

  @override
  bool get endsWhenStale => true;

  @override
  Object get expired => rehearsalReviewExpired;

  @override
  Future<EventRehearsalBootstrap> send(RehearsalSettingsChange change) =>
      ref.read(eventRehearsalRepositoryProvider).applySettings(change);

  @override
  void checkResult(
    RehearsalSettingsReviewed review,
    RehearsalSettingsChange change,
    EventRehearsalBootstrap result,
  ) => change.requireResult(result);

  /// The nullable group selects runtime configuration; a group selects its rule.
  /// A pending decision takes precedence over any newly requested destination.
  void open(RehearsalAssistanceReview session, {String? groupId}) {
    final groups = session.snapshot.settingsReview?.groups;
    if (!isBusy &&
        groupId != null &&
        groups != null &&
        !groups.containsKey(groupId)) {
      throw const ValidationException('Review a configured practice group.');
    }
    openReview(RehearsalSettingsReviewed(session, groupId));
  }

  void select(RehearsalSettingsDecision? decision) => stage((review) {
    if (decision is RehearsalSetRule
        ? decision.groupId != review.groupId
        : decision != null && review.groupId != null) {
      throw const ValidationException(
        'Review this settings decision in its own form.',
      );
    }
    return decision == null
        ? null
        : RehearsalSettingsChange(
            snapshot: review.snapshot,
            decision: decision,
            clientActionId: newLiveWriteId('practice_settings_'),
          );
  });
}

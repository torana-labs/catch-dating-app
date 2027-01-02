import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_cases_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_cases.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_cases_repository.dart';
import 'package:catch_live/domain/event_assistance_case_change.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_case_editor.g.dart';

typedef AssistanceCaseEditorState =
    LiveDecisionState<
      EventAssistanceCaseReview,
      EventAssistanceCaseChange,
      EventAssistanceCaseResult
    >;
typedef AssistanceCaseForm =
    LiveDecisionForm<
      EventAssistanceCaseReview,
      EventAssistanceCaseChange,
      EventAssistanceCaseResult
    >;

extension AssistanceCaseFormDecision on AssistanceCaseForm {
  AssistanceCaseDecision? get decision => change?.decision;
}

/// One case owns one pending decision across page refresh and sheet closure.
@riverpod
class EventAssistanceCaseEditor extends _$EventAssistanceCaseEditor
    with LiveDecisions {
  @override
  AssistanceCaseEditorState build(EventAssistanceCaseScope scope) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: caseReviewSessionChanged,
    other: 'Choose the reviewed help request.',
    stale: 'Reload the current help request.',
    nothingChosen: 'Review a help request action before continuing.',
    nothingToRetry: 'There is no help request action to retry.',
  );

  @override
  bool belongs(EventAssistanceCaseReview review) =>
      review.request.scope == scope;

  @override
  ProviderBase<AsyncValue<Object?>> readOf(EventAssistanceCaseReview review) =>
      eventAssistanceCasesProvider(review.session.page.query);

  void open(EventAssistanceCaseReview review) => openReview(review);

  @override
  Future<EventAssistanceCaseResult> send(EventAssistanceCaseChange change) =>
      ref.read(eventAssistanceCaseCommandsProvider).apply(change);

  @override
  void checkResult(
    EventAssistanceCaseReview review,
    EventAssistanceCaseChange change,
    EventAssistanceCaseResult result,
  ) => result.requireChange(change);

  @override
  void refreshReview(EventAssistanceCaseReview review) => ref
      .read(eventAssistanceCasesProvider(review.session.page.query).notifier)
      .reload();

  /// The reviewed state the server refused. A review of it stays refused until
  /// the listener delivers a different evaluation.
  ({int revision, String sourceHash})? _refused;

  @override
  bool isNewest(EventAssistanceCaseReview review, Object? shown) =>
      _refused !=
      (
        revision: review.request.revision,
        sourceHash: review.request.sourceHash,
      );

  @override
  void afterRefusal(
    EventAssistanceCaseReview review,
    EventAssistanceCaseChange change,
  ) => _refused = (
    revision: change.snapshot.revision,
    sourceHash: change.snapshot.sourceHash,
  );

  @override
  void holdInIndex(AuthenticatedSession account) => ref
      .read(eventAssistancePendingCasesProvider.notifier)
      .retain(scope, account);

  @override
  void releaseFromIndex(AuthenticatedSession? account) => ref
      .read(eventAssistancePendingCasesProvider.notifier)
      .release(scope, account);

  void select(AssistanceCaseDecision? decision) => stage((review) {
    if (decision == null) return null;
    final choices = review.session.page.managerOptions;
    if (decision is AssistanceCaseTransfer &&
        decision.managerUid != review.account.uid &&
        (choices == null || !choices.contains(decision.managerUid))) {
      throw const ValidationException(
        'Choose a host from this request review.',
      );
    }
    return EventAssistanceCaseChange(
      snapshot: review.request,
      actorUid: review.account.uid,
      decision: decision,
      operationId: newLiveWriteId('case:'),
    );
  });
}

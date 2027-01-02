import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_help.dart';
import 'package:catch_host_app/live/rehearsal/rehearsal_decision.dart';
import 'package:catch_live/domain/event_assistance_case_change.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_help_requests.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_help_controller.g.dart';

final class RehearsalHelpReview extends RehearsalRunReview {
  const RehearsalHelpReview(super.session, this.request);
  final RehearsalOpenHelpCase request;
  RehearsalHelpScope get scope => rehearsalHelpScope(snapshot, request);
  @override
  bool get canDecide => isCurrent;
}

typedef RehearsalHelpEditorState =
    LiveDecisionState<
      RehearsalHelpReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;
typedef RehearsalHelpForm =
    LiveDecisionForm<
      RehearsalHelpReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;

extension RehearsalHelpDecision on RehearsalHelpForm {
  AssistanceCaseDecision? get decision =>
      (change?.command as RehearsalResolveAssistance?)?.decision;
}

/// One case owns one pending decision across page refresh and sheet closure.
@riverpod
class EventRehearsalHelpController extends _$EventRehearsalHelpController
    with LiveDecisions, RehearsalDecisions, RehearsalCommands {
  @override
  RehearsalHelpEditorState build(RehearsalHelpScope scope) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Choose the reviewed help request.',
    stale: 'Reload the current help request.',
    nothingChosen: 'Review a help request action before continuing.',
    nothingToRetry: 'There is no help request action to retry.',
  );

  @override
  bool belongs(RehearsalHelpReview review) => review.scope == scope;

  @override
  void holdInIndex(AuthenticatedSession account) => ref
      .read(eventRehearsalPendingHelpProvider.notifier)
      .retain(scope, account);

  @override
  void releaseFromIndex(AuthenticatedSession? account) => ref
      .read(eventRehearsalPendingHelpProvider.notifier)
      .release(scope, account);

  void open(RehearsalAssistanceReview session, RehearsalOpenHelpCase request) =>
      openReview(RehearsalHelpReview(session, request));

  void select(AssistanceCaseDecision? decision) => stage((review) {
    if (decision == null) return null;
    final choices = review.snapshot.helpRequests?.managerOptions;
    if (decision is AssistanceCaseTransfer &&
        decision.managerUid != review.account.uid &&
        (choices == null || !choices.contains(decision.managerUid))) {
      throw const ValidationException(
        'Choose a host from this request review.',
      );
    }
    return RehearsalAssistanceChange(
      snapshot: review.snapshot,
      command: RehearsalResolveAssistance(
        snapshot: review.request,
        actorUid: review.account.uid,
        decision: decision,
      ),
      clientActionId: newLiveWriteId('help_'),
    );
  });
}

import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/rehearsal_decision.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_accountability.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_accountability_controller.g.dart';

final class RehearsalVisitReview extends RehearsalRunReview {
  const RehearsalVisitReview(super.session, this.visit);
  final RehearsalActionableAccountability visit;

  @override
  bool get isInRun =>
      session.snapshot.accountabilityReviews?.rows.any(
        (row) => identical(row, visit),
      ) ??
      false;
}

typedef RehearsalAccountabilityEditorState =
    LiveDecisionState<
      RehearsalVisitReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;

/// One synthetic guest owns one pending decision across refresh and closure.
@riverpod
class EventRehearsalAccountabilityController
    extends _$EventRehearsalAccountabilityController
    with LiveDecisions, RehearsalDecisions, RehearsalCommands {
  @override
  RehearsalAccountabilityEditorState build(
    RehearsalAccountabilityScope scope,
  ) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Choose the reviewed practice guest.',
    stale: 'Reload the current practice visit.',
    nothingChosen: 'Resolve the pending visit decision first.',
    nothingToRetry: 'There is no visit decision to retry.',
  );

  @override
  bool belongs(RehearsalVisitReview review) => review.visit.scope == scope;

  void open(
    RehearsalAssistanceReview session,
    RehearsalActionableAccountability visit,
  ) => openReview(RehearsalVisitReview(session, visit));

  Future<EventRehearsalBootstrap> resolve(
    AssistanceVisitDisposition disposition,
  ) {
    final form = openForm;
    if (form?.result != null &&
        (form!.change!.command as RehearsalResolveAccountability).disposition !=
            disposition) {
      return Future.error(
        const ValidationException(
          'Review the current visit before correcting it.',
        ),
      );
    }
    return decide(
      (review) => RehearsalAssistanceChange(
        snapshot: review.snapshot,
        command: RehearsalResolveAccountability(
          snapshot: review.visit,
          disposition: disposition,
        ),
        clientActionId: newLiveWriteId('visit_'),
      ),
    );
  }
}

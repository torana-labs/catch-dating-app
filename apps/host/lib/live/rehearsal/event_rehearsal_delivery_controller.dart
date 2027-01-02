import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_assistance_view_model.dart';
import 'package:catch_host_app/live/rehearsal/event_rehearsal_pending_deliveries.dart';
import 'package:catch_host_app/live/rehearsal/rehearsal_decision.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_rehearsal_assistance_command.dart';
import 'package:catch_live/domain/event_rehearsal_delivery_reviews.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_rehearsal_delivery_controller.g.dart';

final class RehearsalDeliveryReview extends RehearsalRunReview {
  const RehearsalDeliveryReview(super.session, this.delivery);
  final RehearsalActionableDelivery delivery;
  @override
  bool get canDecide => isCurrent;

  @override
  bool get isInRun =>
      session.snapshot.deliveryReviews?.deliveries.any(
        (row) => identical(row, delivery),
      ) ??
      false;
}

typedef RehearsalDeliveryEditorState =
    LiveDecisionState<
      RehearsalDeliveryReview,
      RehearsalAssistanceChange,
      EventRehearsalBootstrap
    >;

/// One message owns one pending request across page refreshes and sheet closure.
@riverpod
class EventRehearsalDeliveryController
    extends _$EventRehearsalDeliveryController
    with LiveDecisions, RehearsalDecisions, RehearsalCommands {
  @override
  RehearsalDeliveryEditorState build(RehearsalDeliveryScope scope) => start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: rehearsalReviewSessionChanged,
    other: 'Choose the reviewed practice message.',
    stale: 'Reload the current practice delivery.',
    nothingChosen: 'Resolve the pending handoff first.',
    nothingToRetry: 'There is no handoff to retry.',
  );

  @override
  bool belongs(RehearsalDeliveryReview review) =>
      review.delivery.scope == scope;

  @override
  void holdInIndex(AuthenticatedSession account) => ref
      .read(eventRehearsalPendingDeliveriesProvider.notifier)
      .retain(scope, account);

  @override
  void releaseFromIndex(AuthenticatedSession? account) => ref
      .read(eventRehearsalPendingDeliveriesProvider.notifier)
      .release(scope, account);

  void open(
    RehearsalAssistanceReview session,
    RehearsalActionableDelivery delivery,
  ) => openReview(RehearsalDeliveryReview(session, delivery));

  Future<EventRehearsalBootstrap> takeOver() => decide(
    (review) => RehearsalAssistanceChange(
      snapshot: review.snapshot,
      command: RehearsalTakeDelivery(
        snapshot: review.delivery,
        actorUid: review.account.uid,
      ),
      clientActionId: newLiveWriteId('handoff_'),
    ),
  );

  @override
  void reload() {
    if (!mayReload) {
      throw const ValidationException('Confirm the pending handoff first.');
    }
    close();
  }
}

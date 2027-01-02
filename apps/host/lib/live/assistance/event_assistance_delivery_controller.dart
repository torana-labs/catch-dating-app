import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_deliveries_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_pending_deliveries.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_host_app/live/assistance/live_write.dart';
import 'package:catch_live/data/event_assistance_deliveries_repository.dart';
import 'package:catch_live/domain/event_assistance_delivery_change.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_delivery_controller.g.dart';

typedef AssistanceDeliveryEditorState =
    LiveDecisionState<
      EventAssistanceDeliveryReview,
      EventAssistanceDeliveryChange,
      EventAssistanceDeliveryResult
    >;
typedef AssistanceDeliveryForm =
    LiveDecisionForm<
      EventAssistanceDeliveryReview,
      EventAssistanceDeliveryChange,
      EventAssistanceDeliveryResult
    >;

extension AssistanceDeliveryHandoff on AssistanceDeliveryForm {
  bool get canTakeOver => canSelect;
}

/// One message owns one pending request across page refreshes and sheet closure.
@riverpod
class EventAssistanceDeliveryController
    extends _$EventAssistanceDeliveryController
    with LiveDecisions {
  @override
  AssistanceDeliveryEditorState build(EventAssistanceDeliveryScope scope) =>
      start();

  @override
  LiveDecisionWords get words => const LiveDecisionWords(
    sessionChanged: deliveryReviewSessionChanged,
    other: 'Choose the reviewed message.',
    stale: 'Reload the current delivery review.',
    nothingChosen: 'Resolve the pending handoff first.',
    nothingToRetry: 'There is no handoff to retry.',
  );

  @override
  bool belongs(EventAssistanceDeliveryReview review) =>
      review.delivery.scope == scope;

  @override
  AsyncValue<Object?> readOf(EventAssistanceDeliveryReview review) =>
      ref.read(eventAssistanceDeliveriesProvider(review.session.page.query));

  @override
  Future<EventAssistanceDeliveryResult> send(
    EventAssistanceDeliveryChange change,
  ) => ref.read(eventAssistanceDeliveriesRepositoryProvider).apply(change);

  @override
  void checkResult(
    EventAssistanceDeliveryReview review,
    EventAssistanceDeliveryChange change,
    EventAssistanceDeliveryResult result,
  ) => result.requireChange(change);

  @override
  void readAgain(EventAssistanceDeliveryReview review) {}

  /// The reviewed state the server refused. A review of it stays refused until
  /// the listener delivers a different evaluation.
  ({int revision, String reviewHash})? _refused;

  @override
  bool isNewest(EventAssistanceDeliveryReview review, Object? shown) =>
      _refused !=
      (
        revision: review.delivery.revision,
        reviewHash: review.delivery.reviewHash,
      );

  @override
  void afterRefusal(
    EventAssistanceDeliveryReview review,
    EventAssistanceDeliveryChange change,
  ) => _refused = (
    revision: change.snapshot.revision,
    reviewHash: change.snapshot.reviewHash,
  );

  @override
  void holdInIndex(AuthenticatedSession account) => ref
      .read(eventAssistancePendingDeliveriesProvider.notifier)
      .retain(scope, account);

  @override
  void releaseFromIndex(AuthenticatedSession? account) => ref
      .read(eventAssistancePendingDeliveriesProvider.notifier)
      .release(scope, account);

  @override
  void reload() {
    if (!mayReload) {
      throw const ValidationException('Confirm the pending handoff first.');
    }
    super.reload();
  }

  Future<EventAssistanceDeliveryResult> takeOver() => decide(
    (review) => EventAssistanceDeliveryChange(
      snapshot: review.delivery,
      actorUid: review.account.uid,
      operationId: newLiveWriteId('handoff:'),
    ),
  );
}

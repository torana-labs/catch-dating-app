import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_page_review.dart';
import 'package:catch_live/data/event_assistance_deliveries_repository.dart';
import 'package:catch_live/domain/event_assistance_deliveries_page.dart';
import 'package:catch_live/domain/event_assistance_delivery.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_deliveries_provider.g.dart';

typedef EventAssistanceDeliveriesSession =
    LivePage<EventAssistanceDeliveriesPage>;

extension EventAssistanceDeliveryReviews on EventAssistanceDeliveriesSession {
  EventAssistanceDeliveryReview review(AssistanceActionableDelivery request) {
    if (!isCurrent || !page.deliveries.any((row) => identical(row, request))) {
      throw ArgumentError('Review a request from this page snapshot.');
    }
    return EventAssistanceDeliveryReview._(this, request);
  }
}

final class EventAssistanceDeliveryReview
    extends LiveRowReview<EventAssistanceDeliveriesPage> {
  const EventAssistanceDeliveryReview._(super.session, this.delivery);
  final AssistanceActionableDelivery delivery;

  /// Unchanged means still offering a handoff, same revision and hash.
  @override
  bool isUnchangedIn(EventAssistanceDeliveriesPage page) => page.deliveries.any(
    (row) =>
        row is AssistanceActionableDelivery &&
        row.scope == delivery.scope &&
        row.revision == delivery.revision &&
        row.reviewHash == delivery.reviewHash,
  );
}

const deliveryReviewSessionChanged = BackendOperationException(
  code: 'session-changed',
  message: 'Your sign-in changed. Reload message deliveries before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review message delivery',
    resource: 'eventAssistanceMessages',
  ),
);

@riverpod
class EventAssistanceDeliveries extends _$EventAssistanceDeliveries
    with LiveAccountRead {
  @override
  AsyncValue<EventAssistanceDeliveriesSession> build(
    EventAssistanceDeliveryQuery query,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventAssistanceDeliveriesSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceDeliveriesForAccountProvider(query, account: account);
}

/// The delivery page read owner. It is a Firestore listener: it declares no
/// cache tags or lifetime, and commands never invalidate it; the delivery
/// view triggers deliver their result.
@Riverpod(retry: noAutomaticRetry)
Stream<EventAssistanceDeliveriesSession> eventAssistanceDeliveriesForAccount(
  Ref ref,
  EventAssistanceDeliveryQuery query, {
  required AuthenticatedSession account,
}) => watchLivePages(
  ref,
  account,
  sessionChanged: deliveryReviewSessionChanged,
  pages: () =>
      ref.watch(eventAssistanceDeliveriesRepositoryProvider).watchPage(query),
);

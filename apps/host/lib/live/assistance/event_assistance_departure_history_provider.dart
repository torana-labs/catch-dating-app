import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_provider.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_live/data/event_assistance_departure_history_repository.dart';
import 'package:catch_live/domain/event_assistance_departure_history.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_departure_history_provider.g.dart';

final class EventAssistanceDepartureHistorySession {
  const EventAssistanceDepartureHistorySession._(this.account, this.page);
  final AuthenticatedSession account;
  final EventAssistanceDepartureHistoryPage page;
}

/// Account-scoped pages never render a previous sign-in's history on refresh.
@riverpod
class EventAssistanceDepartureHistory extends _$EventAssistanceDepartureHistory
    with LiveAccountRead {
  @override
  AsyncValue<EventAssistanceDepartureHistorySession> build(
    EventAssistanceDepartureHistoryQuery query,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventAssistanceDepartureHistorySession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceDepartureHistoryForAccountProvider(
    query,
    account: account,
  );
}

/// One history page for one sign-in period: Firestore listeners on the
/// group's view and the page of departure views. No cache tags or lifetime;
/// writes never invalidate it.
@Riverpod(retry: noAutomaticRetry)
Stream<EventAssistanceDepartureHistorySession>
eventAssistanceDepartureHistoryForAccount(
  Ref ref,
  EventAssistanceDepartureHistoryQuery query, {
  required AuthenticatedSession account,
}) {
  ref.watch(authenticatedSessionProvider);
  requireLiveAccount(ref, account, checkpointSessionChanged);
  return ref
      .watch(eventAssistanceDepartureHistoryRepositoryProvider)
      .watch(query, actorUid: account.uid)
      .map((page) {
        requireLiveAccount(ref, account, checkpointSessionChanged);
        if (page.query != query || page.actorUid != account.uid) {
          throw const FormatException('Foreign departure history page.');
        }
        return EventAssistanceDepartureHistorySession._(account, page);
      });
}

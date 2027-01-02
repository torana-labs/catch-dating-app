import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_membership_repository.dart';
import 'package:catch_live/domain/event_assistance_membership.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_membership_provider.g.dart';

final class EventAssistanceMembershipSession
    extends LiveViewReview<EventAssistanceMembershipView> {
  EventAssistanceMembershipSession._(super.account, super.view);
}

const membershipSessionChanged = BackendOperationException(
  code: 'session-changed',
  message: 'Your sign-in changed. Reload group membership before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review group membership',
    resource: 'eventAssistanceMemberships',
  ),
);

/// The route consumes this outer provider; old-account data is never rendered.
@riverpod
class EventAssistanceMembership extends _$EventAssistanceMembership
    with LiveAccountRead {
  @override
  AsyncValue<EventAssistanceMembershipSession> build(
    EventAssistanceGuestScope scope,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventAssistanceMembershipSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceMembershipForAccountProvider(scope, account: account);
}

/// The guest's membership for one sign-in period, as this manager reviews
/// it. It is a Firestore listener: no cache tags or lifetime, and writes
/// never invalidate it. Each delivery is a new session and retires the
/// previous one.
@Riverpod(retry: noAutomaticRetry)
Stream<EventAssistanceMembershipSession> eventAssistanceMembershipForAccount(
  Ref ref,
  EventAssistanceGuestScope scope, {
  required AuthenticatedSession account,
}) => watchLiveReviews(
  ref,
  account,
  sessionChanged: membershipSessionChanged,
  views: () => ref
      .watch(eventAssistanceMembershipRepositoryProvider)
      .watch(scope, actorUid: account.uid),
  matches: (view) => view.scope == scope,
  foreign: 'Foreign membership review.',
  review: EventAssistanceMembershipSession._,
);

// A listener error is shown with a retry; it is never retried silently.

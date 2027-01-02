import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_duty_reads.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_departure_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_departure_provider.g.dart';

final class EventDepartureSession
    extends LiveViewReview<EventAssistanceGroupProgressView> {
  EventDepartureSession._(super.account, super.view) {
    if (account.uid != view.actorUid) throw departureSessionChanged;
  }
}

const departureSessionChanged = BackendOperationException(
  code: 'session-changed',
  message: 'Your sign-in changed. Reload departure details before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review group departure',
    resource: 'eventAssistanceGroupProgress',
  ),
);

@riverpod
class EventAssistanceDeparture extends _$EventAssistanceDeparture
    with LiveAccountRead {
  @override
  AsyncValue<EventDepartureSession> build(EventAssistanceGroupScope scope) =>
      start();

  @override
  ProviderBase<AsyncValue<EventDepartureSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceDepartureForAccountProvider(scope, account: account);

  @override
  void reload() {
    refreshGroupDuty(ref, scope);
    super.reload();
  }
}

/// The group's departure view for one sign-in period. It is a Firestore
/// listener: it declares no cache tags or lifetime and writes never
/// invalidate it. Each delivery is a new session and retires the previous
/// one, so a decision built on an older snapshot asks for a fresh review
/// instead of being replaced in the background.
@Riverpod(retry: noAutomaticRetry)
Stream<EventDepartureSession> eventAssistanceDepartureForAccount(
  Ref ref,
  EventAssistanceGroupScope scope, {
  required AuthenticatedSession account,
}) => watchLiveReviews(
  ref,
  account,
  sessionChanged: departureSessionChanged,
  views: () => scope.asStaff
      ? watchGroupDuty(ref, scope, account, (duty) => duty.progress)
      : ref
            .watch(eventAssistanceDepartureRepositoryProvider)
            .watch(scope, actorUid: account.uid),
  matches: (view) => view.scope == scope,
  foreign: 'Foreign departure review.',
  review: EventDepartureSession._,
);

// A listener error is shown with a retry; it is never retried silently.

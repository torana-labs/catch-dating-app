import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_duty_reads.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_accountability_repository.dart';
import 'package:catch_live/domain/event_assistance_accountability.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_accountability_provider.g.dart';

final class EventAssistanceAccountabilitySession
    extends LiveViewReview<EventAssistanceAccountabilityView> {
  EventAssistanceAccountabilitySession._(super.account, super.view);
  @override
  bool get canDecide => view.canResolve;
}

const accountabilitySessionChanged = BackendOperationException(
  code: 'session-changed',
  message:
      'Your sign-in changed. Reload visit accountability before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review visit accountability',
    resource: 'eventAttendees',
  ),
);

/// The route consumes this outer provider; old-account data is never rendered.
@riverpod
class EventAssistanceAccountability extends _$EventAssistanceAccountability
    with LiveAccountRead {
  @override
  AsyncValue<EventAssistanceAccountabilitySession> build(
    EventAssistanceAccountabilityScope scope,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventAssistanceAccountabilitySession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceAccountabilityForAccountProvider(scope, account: account);

  @override
  void reload() {
    refreshGroupDuty(ref, scope.group);
    super.reload();
  }
}

/// The guest's visit review for one sign-in period. It is a Firestore
/// listener: it declares no cache tags or lifetime and writes never
/// invalidate it. Each delivery is a new session and retires the previous
/// one, so a decision built on an older snapshot asks for a fresh review.
@Riverpod(retry: noAutomaticRetry)
Stream<EventAssistanceAccountabilitySession>
eventAssistanceAccountabilityForAccount(
  Ref ref,
  EventAssistanceAccountabilityScope scope, {
  required AuthenticatedSession account,
}) => watchLiveReviews(
  ref,
  account,
  sessionChanged: accountabilitySessionChanged,
  views: () => scope.group.asStaff
      ? watchGroupDuty(
          ref,
          scope.group,
          account,
          (duty) => duty.guests
              .where((guest) => guest.visit?.scope == scope)
              .firstOrNull
              ?.visit,
        )
      : ref.watch(eventAssistanceAccountabilityRepositoryProvider).watch(scope),
  matches: (view) => view.scope == scope,
  foreign: 'Foreign accountability review.',
  review: EventAssistanceAccountabilitySession._,
);

// A listener error is shown with a retry; it is never retried silently.

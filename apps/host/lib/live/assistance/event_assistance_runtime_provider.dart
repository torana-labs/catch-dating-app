import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_runtime_repository.dart';
import 'package:catch_live/domain/event_assistance_runtime_scope.dart';
import 'package:catch_live/domain/event_assistance_runtime_setting.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_runtime_provider.g.dart';

final class AssistanceRuntimeSession
    extends LiveViewReview<AssistanceRuntimeView> {
  AssistanceRuntimeSession._(super.account, super.view);
  @override
  bool get canDecide => isCurrent;
}

const runtimeReviewSessionChanged = BackendOperationException(
  code: 'session-changed',
  message: 'Your sign-in changed. Reload event automation before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review event automation',
    resource: 'eventAssistanceRuntimeConfigs',
  ),
);

@riverpod
class EventAssistanceRuntime extends _$EventAssistanceRuntime
    with LiveAccountRead {
  @override
  AsyncValue<AssistanceRuntimeSession> build(
    EventAssistanceRuntimeScope query,
  ) => start();

  @override
  ProviderBase<AsyncValue<AssistanceRuntimeSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceRuntimeForAccountProvider(query, account: account);
}

/// The event's automation for one sign-in period, without sender choices.
/// It is a Firestore listener: no cache tags or lifetime, and writes never
/// invalidate it. Each delivery is a new session and retires the previous
/// one.
@Riverpod(retry: noAutomaticRetry)
Stream<AssistanceRuntimeSession> eventAssistanceRuntimeForAccount(
  Ref ref,
  EventAssistanceRuntimeScope query, {
  required AuthenticatedSession account,
}) => watchLiveReviews(
  ref,
  account,
  sessionChanged: runtimeReviewSessionChanged,
  views: () => ref.watch(eventAssistanceRuntimeRepositoryProvider).watch(query),
  matches: (view) => view.scope == query,
  foreign: 'Automation settings belong to another event.',
  review: AssistanceRuntimeSession._,
);

// A listener error is shown with a retry; it is never retried silently.

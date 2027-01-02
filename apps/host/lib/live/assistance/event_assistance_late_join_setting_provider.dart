import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_late_join_setting_repository.dart';
import 'package:catch_live/domain/event_assistance_group_progress.dart';
import 'package:catch_live/domain/event_assistance_late_join_setting.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_late_join_setting_provider.g.dart';

final class LateJoinSettingSession extends LiveViewReview<LateJoinSettingView> {
  LateJoinSettingSession._(super.account, super.view);
  @override
  bool get canDecide => isCurrent;
}

const settingReviewSessionChanged = BackendOperationException(
  code: 'session-changed',
  message:
      'Your sign-in changed. Reload assistance settings before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review late arrival settings',
    resource: 'eventAssistanceSettings',
  ),
);

@riverpod
class EventAssistanceLateJoinSetting extends _$EventAssistanceLateJoinSetting
    with LiveAccountRead {
  @override
  AsyncValue<LateJoinSettingSession> build(EventAssistanceGroupScope query) =>
      start();

  @override
  ProviderBase<AsyncValue<LateJoinSettingSession>> readFor(
    AuthenticatedSession account,
  ) =>
      eventAssistanceLateJoinSettingForAccountProvider(query, account: account);
}

/// The group's late-join setting for one sign-in period. It is a Firestore
/// listener: no cache tags or lifetime, and writes never invalidate it. Each
/// delivery is a new session and retires the previous one.
@Riverpod(retry: noAutomaticRetry)
Stream<LateJoinSettingSession> eventAssistanceLateJoinSettingForAccount(
  Ref ref,
  EventAssistanceGroupScope query, {
  required AuthenticatedSession account,
}) => watchLiveReviews(
  ref,
  account,
  sessionChanged: settingReviewSessionChanged,
  views: () =>
      ref.watch(eventAssistanceLateJoinSettingRepositoryProvider).watch(query),
  matches: (view) => view.scope == query,
  foreign: 'Late arrival settings do not match this scope.',
  review: LateJoinSettingSession._,
);

// A listener error is shown with a retry; it is never retried silently.

import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_duty_reads.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_checkpoint_repository.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_checkpoint_provider.g.dart';

final class EventAssistanceCheckpointSession
    extends LiveViewReview<EventAssistanceCheckpointView> {
  EventAssistanceCheckpointSession._(super.account, super.view);
  @override
  bool get canDecide => view.canReport;
  @override
  bool get reloadsAfterSave => true;
}

const checkpointSessionChanged = BackendOperationException(
  code: 'session-changed',
  message:
      'Your sign-in changed. Reload checkpoint arrivals before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review checkpoint arrivals',
    resource: 'eventAssistanceCheckpoints',
  ),
);

/// The route consumes this outer provider; old-account data is never rendered.
@riverpod
class EventAssistanceCheckpoint extends _$EventAssistanceCheckpoint
    with LiveAccountRead {
  @override
  AsyncValue<EventAssistanceCheckpointSession> build(
    EventAssistanceCheckpointScope scope,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventAssistanceCheckpointSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceCheckpointForAccountProvider(scope, account: account);

  @override
  void reload() {
    refreshGroupDuty(ref, scope.group);
    super.reload();
  }
}

/// The checkpoint view for one sign-in period. It is a Firestore listener:
/// no cache tags or lifetime, and writes never invalidate it. Each delivery
/// is a new session and retires the previous one.
@Riverpod(retry: noAutomaticRetry)
Stream<EventAssistanceCheckpointSession> eventAssistanceCheckpointForAccount(
  Ref ref,
  EventAssistanceCheckpointScope scope, {
  required AuthenticatedSession account,
}) => watchLiveReviews(
  ref,
  account,
  sessionChanged: checkpointSessionChanged,
  views: () => scope.group.asStaff
      ? watchGroupDuty(
          ref,
          scope.group,
          account,
          (duty) => duty.checkpoint?.scope == scope ? duty.checkpoint : null,
        )
      : ref
            .watch(eventAssistanceCheckpointRepositoryProvider)
            .watch(scope, actorUid: account.uid),
  matches: (view) => view.scope == scope,
  foreign: 'Foreign checkpoint review.',
  review: EventAssistanceCheckpointSession._,
);

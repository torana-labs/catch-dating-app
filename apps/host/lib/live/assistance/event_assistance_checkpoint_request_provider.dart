import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_checkpoint_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_provider.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_live/domain/event_assistance_checkpoint_request.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_checkpoint_request_provider.g.dart';

final class EventAssistanceCheckpointRequestSession
    extends LiveViewReview<EventAssistanceCheckpointRequestReview> {
  EventAssistanceCheckpointRequestSession._(super.account, super.view);
  @override
  bool get canDecide => view.canAct;
}

const checkpointRequestSessionChanged = BackendOperationException(
  code: 'session-changed',
  message:
      'Your sign-in changed. Reload checkpoint request permissions before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review checkpoint request',
    resource: 'eventAssistanceCheckpoints',
  ),
);

/// The route consumes this outer provider; old-account data is never rendered.
@riverpod
class EventAssistanceCheckpointRequest
    extends _$EventAssistanceCheckpointRequest
    with LiveAccountRead {
  @override
  AsyncValue<EventAssistanceCheckpointRequestSession> build(
    EventAssistanceCheckpointScope scope,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventAssistanceCheckpointRequestSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceCheckpointRequestForAccountProvider(
    scope,
    account: account,
  );

  /// Restarts the checkpoint and group listeners only after they ended in an
  /// error; healthy ones already deliver every change.
  @override
  void reload() {
    reloadAccountRead(
      ref,
      (account) =>
          eventAssistanceCheckpointForAccountProvider(scope, account: account),
    );
    reloadAccountRead(
      ref,
      (account) => eventAssistanceDepartureForAccountProvider(
        scope.group,
        account: account,
      ),
    );
  }
}

/// The checkpoint request review: the checkpoint view and the group's view
/// (the manager's authority) composed on the phone, with no document of its
/// own. A new session follows every delivery of either listener and retires
/// the previous one.
@riverpod
AsyncValue<EventAssistanceCheckpointRequestSession>
eventAssistanceCheckpointRequestForAccount(
  Ref ref,
  EventAssistanceCheckpointScope scope, {
  required AuthenticatedSession account,
}) {
  ref.watch(authenticatedSessionProvider);
  final checkpoint = ref.watch(
    eventAssistanceCheckpointForAccountProvider(scope, account: account),
  );
  final operator = ref.watch(
    eventAssistanceDepartureForAccountProvider(scope.group, account: account),
  );
  final checkpointState = catchAsyncStateFromAsyncValue(checkpoint);
  final operatorState = catchAsyncStateFromAsyncValue(operator);
  if (checkpointState.error case final error?) {
    return AsyncError(error, checkpointState.stackTrace!);
  }
  if (operatorState.error case final error?) {
    return AsyncError(error, operatorState.stackTrace!);
  }
  final checkpointSession = checkpointState.value;
  final operatorSession = operatorState.value;
  if (checkpointSession == null || operatorSession == null) {
    return const AsyncLoading();
  }
  try {
    requireLiveAccount(ref, account, checkpointRequestSessionChanged);
    if (!checkpointSession.isCurrent ||
        operatorSession.view.actorUid != account.uid) {
      throw checkpointRequestSessionChanged;
    }
    final session = EventAssistanceCheckpointRequestSession._(
      account,
      EventAssistanceCheckpointRequestReview(
        checkpoint: checkpointSession.view,
        operator: operatorSession.view,
      ),
    );
    ref.onDispose(() => session.retire());
    return AsyncData(session);
  } on Object catch (error, stackTrace) {
    return AsyncError(error, stackTrace);
  }
}

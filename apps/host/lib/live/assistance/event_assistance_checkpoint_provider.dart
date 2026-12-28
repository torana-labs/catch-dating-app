import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_duty_reads.dart';
import 'package:catch_live/data/event_assistance_checkpoint_repository.dart';
import 'package:catch_live/domain/event_assistance_checkpoint.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/errors/provider_retry_policy.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_checkpoint_provider.g.dart';

final class EventAssistanceCheckpointSession {
  EventAssistanceCheckpointSession._(this.account, this.view);
  final AuthenticatedSession account;
  final EventAssistanceCheckpointView view;
  bool _current = true;
  bool get isCurrent => _current;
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

void requireCheckpointAccount(Ref ref, AuthenticatedSession expected) {
  if (!ref.mounted) throw checkpointSessionChanged;
  final auth = ref.read(authenticatedSessionProvider);
  final authState = catchAsyncStateFromAsyncValue(auth);
  if (!authState.isSettledData || !identical(authState.value, expected)) {
    throw checkpointSessionChanged;
  }
}

/// The route consumes this outer provider; old-account data is never rendered.
@riverpod
class EventAssistanceCheckpoint extends _$EventAssistanceCheckpoint {
  @override
  AsyncValue<EventAssistanceCheckpointSession> build(
    EventAssistanceCheckpointScope scope,
  ) {
    final auth = ref.watch(authenticatedSessionProvider);
    final authState = catchAsyncStateFromAsyncValue(auth);
    if ((authState.isLoading || authState.isRefreshing || authState.retrying)) {
      return const AsyncLoading();
    }
    if (authState.error != null) {
      return AsyncError(authState.error!, authState.stackTrace!);
    }
    final page = ref.watch(
      eventAssistanceCheckpointForAccountProvider(
        scope,
        account: switch (auth) {
          AsyncData(:final value) => value,
          AsyncError(:final error) => throw error,
          AsyncLoading() => throw AssertionError(),
        },
      ),
    );
    final pageState = catchAsyncStateFromAsyncValue(page);
    if ((pageState.isLoading || pageState.isRefreshing || pageState.retrying)) {
      return const AsyncLoading();
    }
    if (pageState.error != null) {
      return AsyncError(pageState.error!, pageState.stackTrace!);
    }
    return page;
  }

  /// Restarts the listener only after it ended in an error.
  void reload() {
    refreshGroupDuty(ref, scope.group);
    final auth = ref.read(authenticatedSessionProvider);
    final authState = catchAsyncStateFromAsyncValue(auth);
    if (!authState.isSettledData || authState.value == null) {
      return;
    }
    final account = authState.value!;
    if (ref
        .read(
          eventAssistanceCheckpointForAccountProvider(scope, account: account),
        )
        .hasError) {
      ref.invalidate(
        eventAssistanceCheckpointForAccountProvider(scope, account: account),
      );
    }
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
}) {
  ref.watch(authenticatedSessionProvider);
  requireCheckpointAccount(ref, account);
  EventAssistanceCheckpointSession? latest;
  ref.onDispose(() => latest?._current = false);
  final views = scope.group.asStaff
      ? watchGroupDuty(
          ref,
          scope.group,
          account,
          (duty) => duty.checkpoint?.scope == scope ? duty.checkpoint : null,
        )
      : ref
            .watch(eventAssistanceCheckpointRepositoryProvider)
            .watch(scope, actorUid: account.uid);
  return views.map((view) {
    requireCheckpointAccount(ref, account);
    if (view.scope != scope) {
      throw const FormatException('Foreign checkpoint review.');
    }
    latest?._current = false;
    return latest = EventAssistanceCheckpointSession._(account, view);
  });
}

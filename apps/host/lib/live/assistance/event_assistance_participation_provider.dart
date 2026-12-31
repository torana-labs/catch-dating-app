import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_live/data/event_assistance_participation_repository.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/catch_async_value_adapter.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_participation_provider.g.dart';

final class EventParticipationSession {
  EventParticipationSession._(this.account, this.view);
  final AuthenticatedSession account;
  final EventAssistanceParticipationView view;
  bool _current = true;
  bool get isCurrent => _current;
}

const participationSessionChanged = BackendOperationException(
  code: 'session-changed',
  message:
      'Your sign-in changed. Reload guest participation before continuing.',
  context: BackendErrorContext(
    service: BackendService.functions,
    action: 'review guest participation',
    resource: 'eventAssistanceGuests',
  ),
);

void requireParticipationAccount(Ref ref, AuthenticatedSession expected) {
  if (!ref.mounted) throw participationSessionChanged;
  final auth = ref.read(authenticatedSessionProvider);
  final authState = catchAsyncStateFromAsyncValue(auth);
  if (!authState.isSettledData || !identical(authState.value, expected)) {
    throw participationSessionChanged;
  }
}

/// The route consumes this outer provider; old-account data is never rendered.
@riverpod
class EventAssistanceParticipationReview
    extends _$EventAssistanceParticipationReview {
  @override
  AsyncValue<EventParticipationSession> build(EventAssistanceGuestScope scope) {
    final auth = ref.watch(authenticatedSessionProvider);
    final authState = catchAsyncStateFromAsyncValue(auth);
    if ((authState.isLoading || authState.isRefreshing || authState.retrying)) {
      return const AsyncLoading();
    }
    if (authState.error != null) {
      return AsyncError(authState.error!, authState.stackTrace!);
    }
    final page = ref.watch(
      eventAssistanceParticipationForAccountProvider(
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

  void reload() {
    final auth = ref.read(authenticatedSessionProvider);
    final authState = catchAsyncStateFromAsyncValue(auth);
    if (!authState.isSettledData || authState.value == null) {
      return;
    }
    ref.invalidate(
      eventAssistanceParticipationForAccountProvider(
        scope,
        account: switch (auth) {
          AsyncData(:final value) => value,
          AsyncError(:final error) => throw error,
          AsyncLoading() => throw AssertionError(),
        },
      ),
    );
  }
}

@riverpod
Future<EventParticipationSession> eventAssistanceParticipationForAccount(
  Ref ref,
  EventAssistanceGuestScope scope, {
  required AuthenticatedSession account,
}) async {
  ref.watch(authenticatedSessionProvider);
  ref.providesTags({EventBreaksTag(scope.eventId)});
  requireParticipationAccount(ref, account);
  final view = await ref
      .watch(eventAssistanceParticipationRepositoryProvider)
      .fetch(scope);
  requireParticipationAccount(ref, account);
  if (view.scope != scope) {
    throw const FormatException('Foreign participation review.');
  }
  final session = EventParticipationSession._(account, view);
  ref.onDispose(() => session._current = false);
  return session;
}

/// The checked-in guests of one event who are on a break or gone, by
/// attendee id. It reads the guest list as it is when it loads, so an
/// arrival never asks the server again; a changed break does.
@riverpod
Future<Map<String, EventAssistanceParticipation>> eventGuestsAway(
  Ref ref, {
  required String organizerId,
  required String eventId,
}) async {
  ref.providesTags({EventBreaksTag(eventId)});
  // Read, not watched: see above. The screen showing this watches the list.
  final guests = await ref.readFirstValue(
    watchEventAttendeesProvider(eventId).future,
  );
  return ref
      .read(eventAssistanceParticipationRepositoryProvider)
      .fetchAway(
        organizerId: organizerId,
        eventId: eventId,
        attendeeIds: [
          for (final guest in guests)
            if (guest.status == EventAttendeeStatus.checkedIn) guest.id,
        ],
      );
}

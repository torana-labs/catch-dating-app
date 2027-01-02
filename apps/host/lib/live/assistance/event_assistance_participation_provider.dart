import 'package:catch_account/data/authenticated_session.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/live/assistance/live_account_read.dart';
import 'package:catch_host_app/live/assistance/live_decision.dart';
import 'package:catch_live/data/event_assistance_participation_repository.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_platform/cache/cache_tags.dart';
import 'package:catch_platform/errors/app_exception.dart';
import 'package:catch_platform/riverpod_ui/first_value_read.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'event_assistance_participation_provider.g.dart';

final class EventParticipationSession
    extends LiveViewReview<EventAssistanceParticipationView> {
  EventParticipationSession._(super.account, super.view);
  @override
  bool get canDecide => isCurrent && view.canChange;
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

/// The route consumes this outer provider; old-account data is never rendered.
@riverpod
class EventAssistanceParticipationReview
    extends _$EventAssistanceParticipationReview
    with LiveAccountRead {
  @override
  AsyncValue<EventParticipationSession> build(
    EventAssistanceGuestScope scope,
  ) => start();

  @override
  ProviderBase<AsyncValue<EventParticipationSession>> readFor(
    AuthenticatedSession account,
  ) => eventAssistanceParticipationForAccountProvider(scope, account: account);

  @override
  bool get isListener => false;
}

@riverpod
Future<EventParticipationSession> eventAssistanceParticipationForAccount(
  Ref ref,
  EventAssistanceGuestScope scope, {
  required AuthenticatedSession account,
}) async {
  ref.watch(authenticatedSessionProvider);
  ref.providesTags({EventBreaksTag(scope.eventId)});
  requireLiveAccount(ref, account, participationSessionChanged);
  final view = await ref
      .watch(eventAssistanceParticipationRepositoryProvider)
      .fetch(scope);
  requireLiveAccount(ref, account, participationSessionChanged);
  if (view.scope != scope) {
    throw const FormatException('Foreign participation review.');
  }
  final session = EventParticipationSession._(account, view);
  ref.onDispose(() => session.retire());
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

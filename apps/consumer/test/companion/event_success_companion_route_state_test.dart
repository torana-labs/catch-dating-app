import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_consumer_app/companion/event_success_companion_screen_state.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/domain/event_success_compatibility_response.dart';
import 'package:catch_l10n/generated/app_localizations_en.dart';
import 'package:catch_live/domain/event_success_arrival_mission.dart';
import 'package:catch_live/domain/event_success_assignment.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_live/domain/event_success_preference.dart';
import 'package:catch_live/domain/event_success_standings.dart';
import 'package:catch_live/domain/event_success_wingman_request.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_profiles/domain/public_profile.dart';
import 'package:catch_profiles/domain/user_profile.dart';
import 'package:catch_test_support/events_test_helpers.dart'
    show buildEvent, buildEventParticipation, buildUser;
import 'package:flutter_test/flutter_test.dart';

final _l10n = AppLocalizationsEn();

void main() {
  group('a guest with no guide to follow is told so', () {
    final event = buildEvent(id: 'event-companion-changes');
    EventSuccessCompanionRouteReason? reason({
      Event? changed,
      EventParticipationStatus status = EventParticipationStatus.signedUp,
      DateTime? now,
    }) => EventSuccessCompanionRouteState.resolveCore(
      l10n: _l10n,
      eventState: CatchAsyncState<Event?>.data(changed ?? event),
      initialEvent: null,
      uidState: const CatchAsyncState<String?>.data('runner-1'),
      profileState: CatchAsyncState<UserProfile?>.data(buildUser()),
      participationState: CatchAsyncState<EventParticipation?>.data(
        buildEventParticipation(event: event, uid: 'runner-1', status: status),
      ),
      planState: CatchAsyncState<EventSuccessPlan?>.data(
        EventSuccessPlan.defaultForEvent(event, now: event.startTime),
      ),
      referenceNow: now ?? event.startTime,
    ).message?.reason;

    test('the host cancels the event', () {
      expect(reason(), isNull);
      expect(
        reason(changed: event.copyWith(status: EventLifecycleStatus.cancelled)),
        EventSuccessCompanionRouteReason.canceled,
      );
    });

    test('the place is given up, or never was one', () {
      for (final status in [
        EventParticipationStatus.cancelled,
        EventParticipationStatus.waitlisted,
      ]) {
        expect(
          reason(status: status),
          EventSuccessCompanionRouteReason.noBooking,
        );
      }
    });

    test('the event ends without them, not for one who came', () {
      expect(reason(now: event.endTime), EventSuccessCompanionRouteReason.over);
      expect(
        reason(now: event.endTime, status: EventParticipationStatus.attended),
        isNull,
      );
    });
  });

  test('companion route state maps moment loading and retry intent', () {
    final event = buildEvent(id: 'event-companion-moment-state');
    final plan = EventSuccessPlan.defaultForEvent(event, now: event.startTime);
    final profile = buildUser();
    final participation = buildEventParticipation(
      event: event,
      uid: 'runner-1',
    );
    final ready =
        EventSuccessCompanionRouteState.resolveCore(
              l10n: _l10n,
              eventState: CatchAsyncState<Event?>.data(event),
              initialEvent: null,
              uidState: const CatchAsyncState<String?>.data('runner-1'),
              profileState: CatchAsyncState<UserProfile?>.data(profile),
              participationState: CatchAsyncState<EventParticipation?>.data(
                participation,
              ),
              planState: CatchAsyncState<EventSuccessPlan?>.data(plan),
              referenceNow: event.startTime,
            )
            .withArrivalMission(
              const CatchAsyncState<EventSuccessArrivalMission?>.data(null),
            )
            .withCompatibilityResponse(
              const CatchAsyncState<EventSuccessCompatibilityResponse?>.data(
                null,
              ),
            );

    final loading = ready.withMomentData(
      feedbackState: const CatchAsyncState<EventSuccessFeedback?>.loading(),
      preferenceState: const CatchAsyncState<EventSuccessPreference?>.data(
        null,
      ),
      wingmanCandidatesState: const CatchAsyncState<List<PublicProfile>>.data(
        [],
      ),
      wingmanRequestState:
          const CatchAsyncState<EventSuccessWingmanRequest?>.data(null),
      assignmentState: const CatchAsyncState<EventSuccessAssignment?>.data(
        null,
      ),
      rotationState: const CatchAsyncState<EventSuccessAssignment?>.data(null),
      standingsState: const CatchAsyncState<EventSuccessStandings?>.data(null),
    );
    expect(loading.status, EventSuccessCompanionRouteStatus.loading);

    final preferenceError = StateError('preference failed');
    final preferenceFailed = ready.withMomentData(
      feedbackState: const CatchAsyncState<EventSuccessFeedback?>.data(null),
      preferenceState: CatchAsyncState<EventSuccessPreference?>.error(
        preferenceError,
      ),
      wingmanCandidatesState: const CatchAsyncState<List<PublicProfile>>.data(
        [],
      ),
      wingmanRequestState:
          const CatchAsyncState<EventSuccessWingmanRequest?>.data(null),
      assignmentState: const CatchAsyncState<EventSuccessAssignment?>.data(
        null,
      ),
      rotationState: const CatchAsyncState<EventSuccessAssignment?>.data(null),
      standingsState: const CatchAsyncState<EventSuccessStandings?>.data(null),
    );
    expect(preferenceFailed.status, EventSuccessCompanionRouteStatus.error);
    expect(preferenceFailed.error, preferenceError);
    expect(
      preferenceFailed.retryIntent,
      EventSuccessCompanionRetryIntent.preference,
    );

    final standingsError = StateError('standings failed');
    final standingsFailed = ready.withMomentData(
      feedbackState: const CatchAsyncState<EventSuccessFeedback?>.data(null),
      preferenceState: const CatchAsyncState<EventSuccessPreference?>.data(
        null,
      ),
      wingmanCandidatesState: const CatchAsyncState<List<PublicProfile>>.data(
        [],
      ),
      wingmanRequestState:
          const CatchAsyncState<EventSuccessWingmanRequest?>.data(null),
      assignmentState: const CatchAsyncState<EventSuccessAssignment?>.data(
        null,
      ),
      rotationState: const CatchAsyncState<EventSuccessAssignment?>.data(null),
      standingsState: CatchAsyncState<EventSuccessStandings?>.error(
        standingsError,
      ),
    );
    expect(standingsFailed.error, standingsError);
    expect(
      standingsFailed.retryIntent,
      EventSuccessCompanionRetryIntent.standings,
    );
  });
}

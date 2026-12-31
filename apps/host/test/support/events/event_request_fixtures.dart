import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/events.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:flutter_riverpod/misc.dart';

import 'events_fixtures.dart';

/// One event with people asking to join and people waiting for a place, read
/// the way the Guests view reads it.
final requestsEvent = HostEventRequest(
  organizerId: HostOperationsFixtures.primaryOrganizer.id,
  eventId: tonightEvent.id,
);

typedef RequestGuest = ({String name, EventRequestPile? pile});

EventAttendee _waiting(String uid, String name, {EventRequestPile? pile}) =>
    eventsAttendee(
      'a-$uid',
      name,
      status: EventAttendeeStatus.waitlisted,
    ).copyWith(linkedUid: uid, requestPile: pile);

/// The Guests view's reads: 14 booked, [asked] waiting for an answer and
/// [waitlist] for a place, by account.
List<Override> requestOverrides({
  required Map<String, RequestGuest> asked,
  Map<String, String> waitlist = const {},
  int capacity = 20,
  int priceInPaise = 0,
}) {
  final organizer = HostOperationsFixtures.primaryOrganizer;
  final id = requestsEvent.eventId;
  return [
    uidProvider.overrideWith((ref) => Stream.value(organizer.hostUserId)),
    watchOrganizerProvider(
      organizer.id,
    ).overrideWith((ref) => Stream.value(organizer)),
    hostEventWorkspaceControllerProvider(
      requestsEvent,
    ).overrideWithValue(workspaceReady()),
    watchEventProvider(id).overrideWith(
      (ref) => Stream.value(
        tonightEvent.copyWith(
          capacityLimit: capacity,
          priceInPaise: priceInPaise,
        ),
      ),
    ),
    watchEventAttendeesProvider(id).overrideWith(
      (ref) => Stream.value([
        for (var index = 0; index < 14; index++)
          eventsAttendee('booked-$index', 'Booked $index'),
        for (final MapEntry(:key, :value) in asked.entries)
          _waiting(key, value.name, pile: value.pile),
        for (final MapEntry(:key, :value) in waitlist.entries)
          _waiting(key, value),
      ]),
    ),
    watchEventParticipationsForEventProvider(id).overrideWith(
      (ref) => Stream.value([
        for (final (index, uid) in asked.keys.indexed)
          EventParticipation(
            id: '${id}_$uid',
            eventId: id,
            organizerId: eventsOrganizerId,
            uid: uid,
            status: EventParticipationStatus.waitlisted,
            createdAt: eventsNow.subtract(Duration(hours: 40 - index)),
            updatedAt: eventsNow,
            hostApprovalStatus: EventJoinRequestStatus.pending,
          ),
      ]),
    ),
    hostEventRosterInsightsProvider(id).overrideWith(
      (ref) => Stream.value(
        HostEventRosterInsights(
          eventId: id,
          organizerId: eventsOrganizerId,
          cutoffAt: eventsNow,
          sourceCoverage: HostRosterInsightCoverage.exact,
          spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
          rows: const [],
          computedAt: eventsNow,
        ),
      ),
    ),
  ];
}

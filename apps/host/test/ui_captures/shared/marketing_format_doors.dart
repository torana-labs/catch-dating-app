// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.
//
// The door on each kind of night the website's organizer pages speak to: a
// full pottery workshop, a Sunday run, a long-table supper and a pub crawl.

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/crm/host_contacts_repository.dart';
import 'package:catch_audience/domain/crm/host_event_roster_insights.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/data/event_participation_repository.dart';
import 'package:catch_bookings/data/host_attendance_outbox.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_bookings/domain/event_participation.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/door/door_screen.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/capture_viewer.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart' show AsyncData;

import 'door_capture.dart' show CaptureHostAttendanceOutboxStore;

/// A guest at the door: their name, the nights they have been to before and
/// what they paid, in paise.
typedef MarketingDoorGuest = ({String name, int nights, int? paidMinor});

/// One kind of night at its door, a few minutes after it opened.
class MarketingDoorNight {
  MarketingDoorNight({
    required this.id,
    required this.name,
    required this.kind,
    required this.startsAt,
    required this.now,
    required this.places,
    required this.place,
    required this.arriving,
    required this.checkedIn,
    this.waiting = const <String>[],
    this.filter,
  });

  final String id;
  final String name;
  final ActivityKind kind;
  final DateTime startsAt;
  final DateTime now;
  final int places;
  final String place;
  final List<MarketingDoorGuest> arriving;
  final List<MarketingDoorGuest> checkedIn;
  final List<String> waiting;

  /// The list the door opens on; null keeps Arriving.
  final DoorFilter? filter;

  late final Event event = HostOperationsFixtures.event(
    id: id,
    organizer: HostOperationsFixtures.primaryOrganizer,
    start: startsAt,
    bookedCount: arriving.length + checkedIn.length,
    waitlistedCount: waiting.length,
    capacityLimit: places,
    activityKind: kind,
    meetingPoint: place,
  ).copyWith(name: name);

  EventAttendee _attendee(
    String attendeeId,
    String name, {
    EventAttendeeStatus status = EventAttendeeStatus.registered,
    String? uid,
    DateTime? checkedInAt,
    int? paidMinor,
  }) => EventAttendee(
    id: attendeeId,
    eventId: event.id,
    organizerId: event.organizerId,
    displayName: name,
    searchName: name.toLowerCase(),
    source: uid == null
        ? EventAttendeeSource.hostImport
        : EventAttendeeSource.catchBooking,
    status: status,
    linkedUid: uid,
    checkedInAt: checkedInAt,
    revenueAmountMinor: paidMinor,
    revenueCurrency: paidMinor == null ? null : 'INR',
    createdAt: now.subtract(const Duration(days: 3)),
    updatedAt: now.subtract(const Duration(days: 3)),
  );

  List<EventAttendee> get _attendees => [
    for (final (index, guest) in arriving.indexed)
      _attendee('$id-arriving-$index', guest.name, paidMinor: guest.paidMinor),
    for (final (index, guest) in checkedIn.indexed)
      _attendee(
        '$id-in-$index',
        guest.name,
        status: EventAttendeeStatus.checkedIn,
        checkedInAt: now.subtract(Duration(minutes: 1 + index)),
        paidMinor: guest.paidMinor,
      ),
    for (final (index, name) in waiting.indexed)
      _attendee(
        '$id-waiting-$index',
        name,
        status: EventAttendeeStatus.waitlisted,
        uid: '$id-u-$index',
      ),
  ];

  List<EventParticipation> get _participations => [
    for (final (index, _) in waiting.indexed)
      EventParticipation(
        id: '${event.id}_$id-u-$index',
        eventId: event.id,
        organizerId: event.organizerId,
        uid: '$id-u-$index',
        status: EventParticipationStatus.waitlisted,
        waitlistedAt: now.subtract(Duration(days: 1 + index)),
        createdAt: now.subtract(Duration(days: 1 + index)),
        updatedAt: now.subtract(Duration(days: 1 + index)),
      ),
  ];

  HostEventRosterInsight _label(String attendeeId, int nights) =>
      HostEventRosterInsight(
        attendeeId: attendeeId,
        contactId: null,
        availability: HostRosterInsightAvailability.ready,
        signals: {
          nights == 0
              ? HostRosterInsightSignal.firstTime
              : HostRosterInsightSignal.returning,
        },
        priorAttendedEventCount: nights,
        priorExpectedEventCount: nights,
        priorNoShowCount: 0,
        lastAttendedAt: null,
        attendanceRate: null,
        catchSpend: const [],
      );

  HostEventRosterInsights get _labels => HostEventRosterInsights(
    eventId: event.id,
    organizerId: event.organizerId,
    cutoffAt: event.startTime,
    sourceCoverage: HostRosterInsightCoverage.exact,
    spendCoverage: HostRosterSpendCoverage.catchPaymentsOnly,
    rows: [
      for (final (index, guest) in arriving.indexed)
        _label('$id-arriving-$index', guest.nights),
      for (final (index, guest) in checkedIn.indexed)
        _label('$id-in-$index', guest.nights),
    ],
    computedAt: now,
  );

  List<Object> get overrides => [
    uidProvider.overrideWithValue(const AsyncData<String?>(captureViewerUid)),
    appConnectivityProvider.overrideWith(
      (ref) =>
          Stream.value(const <ConnectivityResult>[ConnectivityResult.wifi]),
    ),
    hostAttendanceOutboxStoreProvider.overrideWithValue(
      CaptureHostAttendanceOutboxStore(),
    ),
    watchEventProvider(event.id).overrideWith((ref) => Stream.value(event)),
    watchEventAttendeesProvider(
      event.id,
    ).overrideWith((ref) => Stream.value(_attendees)),
    watchEventParticipationsForEventProvider(
      event.id,
    ).overrideWith((ref) => Stream.value(_participations)),
    hostEventRosterInsightsProvider(
      event.id,
    ).overrideWith((ref) => Stream.value(_labels)),
  ];

  Widget capture() =>
      DoorScreen(eventId: event.id, initialEvent: event, initialFilter: filter);
}

MarketingDoorGuest _guest(String name, int nights, [int? paidMinor]) =>
    (name: name, nights: nights, paidMinor: paidMinor);

/// Saturday's pottery class: all twelve places booked and a waitlist.
final marketingWorkshopDoor = MarketingDoorNight(
  id: 'marketing-door-workshop',
  name: 'Pottery Basics Workshop',
  kind: ActivityKind.openActivity,
  startsAt: DateTime(2026, 10, 24, 11),
  now: DateTime(2026, 10, 24, 10, 52),
  places: 12,
  place: 'Kiln Room, Bandra West',
  arriving: [
    _guest('Aanya Sharma', 0, 180000),
    _guest('Dev Patel', 3, 180000),
    _guest('Ishita Rao', 0, 180000),
    _guest('Kabir Rao', 5, 180000),
    _guest('Rhea Kapoor', 2, 180000),
  ],
  checkedIn: [
    _guest('Meera Iyer', 4, 180000),
    _guest('Sameer Shah', 0, 180000),
    _guest('Tara Menon', 1, 180000),
    _guest('Neel Verma', 0, 180000),
    _guest('Sana Qureshi', 2, 180000),
    _guest('Arjun Iyer', 0, 180000),
    _guest('Leela Joshi', 6, 180000),
  ],
  waiting: const ['Zoya Merchant', 'Nikhil Rao', 'Priya Das', 'Omar Sheikh'],
);

/// The Sunday run's meeting point, ten minutes before it sets off.
final marketingRunDoor = MarketingDoorNight(
  id: 'marketing-door-run',
  name: 'Sunday Social Run',
  kind: ActivityKind.socialRun,
  startsAt: DateTime(2026, 11, 8, 6, 30),
  now: DateTime(2026, 11, 8, 6, 24),
  places: 40,
  place: 'Carter Road Jetty',
  filter: DoorFilter.checkedIn,
  arriving: [
    for (final name in const [
      'Arjun Kulkarni',
      'Diya Bose',
      'Farhan Ali',
      'Ira Banerjee',
      'Karan Malhotra',
      'Nisha Kapoor',
      'Rohan Das',
      'Zain Khan',
    ])
      _guest(name, 1),
  ],
  checkedIn: [
    for (final (index, name) in const [
      'Meher Shah',
      'Dev Patel',
      'Ira Kapoor',
      'Sam Thomas',
      'Tara Menon',
      'Kabir Rao',
      'Neel Shah',
      'Rhea Kapoor',
      'Arjun Iyer',
      'Zoya Ali',
      'Anika Rao',
      'Sameer Shah',
      'Aanya Sharma',
      'Ishaan Bose',
      'Priya Menon',
      'Vikram Nair',
      'Leela Joshi',
      'Omar Sheikh',
      'Tanvi Shah',
      'Aditya Rao',
      'Maya Pillai',
      'Raghav Sethi',
      'Sana Khan',
      'Rohan Mehra',
    ].indexed)
      _guest(name, index % 4),
  ],
);

/// The long-table supper as guests come in for a welcome drink.
final marketingSupperDoor = MarketingDoorNight(
  id: 'marketing-door-supper',
  name: 'Long Table Supper',
  kind: ActivityKind.dinner,
  startsAt: DateTime(2026, 11, 4, 20),
  now: DateTime(2026, 11, 4, 20, 6),
  places: 14,
  place: 'Harbour Room, Bandra West',
  arriving: [
    _guest('Anika Rao', 0, 249900),
    _guest('Dev Patel', 2, 249900),
    _guest('Ishaan Bose', 0, 249900),
    _guest('Meera Nair', 4, 249900),
    _guest('Rohan Mehra', 1, 249900),
  ],
  checkedIn: [
    _guest('Aanya Sharma', 6, 249900),
    _guest('Kabir Rao', 0, 249900),
    _guest('Rhea Kapoor', 3, 249900),
    _guest('Tara Menon', 0, 249900),
    _guest('Sam Thomas', 1, 249900),
    _guest('Priya Das', 0, 249900),
    _guest('Neel Shah', 2, 249900),
    _guest('Zoya Ali', 0, 249900),
    _guest('Arjun Iyer', 5, 249900),
  ],
  waiting: const ['Nikhil Rao', 'Sana Khan'],
);

/// The first bar of Friday's crawl as the group gathers.
final marketingCrawlDoor = MarketingDoorNight(
  id: 'marketing-door-crawl',
  name: 'Friday Bandra Pub Crawl',
  kind: ActivityKind.barCrawl,
  startsAt: DateTime(2026, 11, 6, 19, 30),
  now: DateTime(2026, 11, 6, 19, 41),
  places: 30,
  place: 'The Canteen, Bandra West',
  arriving: [
    _guest('Aanya Sharma', 0, 79900),
    _guest('Arjun Iyer', 2, 79900),
    _guest('Ira Kapoor', 0, 79900),
    _guest('Neel Shah', 5, 79900),
    _guest('Rhea Kapoor', 1, 79900),
    _guest('Zoya Ali', 0, 79900),
  ],
  checkedIn: [
    for (final (index, name) in const [
      'Meher Shah',
      'Kabir Rao',
      'Dev Patel',
      'Tara Menon',
      'Sam Thomas',
      'Vikram Sethi',
      'Sana Khan',
      'Rohan Mehra',
      'Priya Das',
      'Ishaan Bose',
      'Meera Nair',
      'Karan Malhotra',
      'Diya Bose',
      'Omar Sheikh',
      'Tanvi Shah',
      'Aditya Rao',
      'Nisha Kapoor',
      'Farhan Ali',
    ].indexed)
      _guest(name, index % 3, 79900),
  ],
);

import 'package:catch_dating_app/contexts/account/data/auth_repository.dart';
import 'package:catch_dating_app/contexts/bookings/bookings.dart'
    show
        watchAttendedEventCardsProvider,
        watchSavedEventCardsProvider,
        watchSignedUpEventCardsProvider;
import 'package:catch_dating_app/contexts/events/domain/event.dart';
import 'package:catch_dating_app/contexts/events/domain/guest_event_card.dart';
import 'package:catch_dating_app/contexts/organizers/data/organizer_name_lookup.dart';
import 'package:catch_dating_app/events/presentation/calendar/calendar_screen.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/design_fixtures/utility_surface_fixtures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../support/page_preview.dart';
import '../support/widgetbook_harness.dart';
import 'fixtures.dart';
import 'preview.dart';

final _calendarJoinedEvents = <Event>[
  _calendarEvent(
    id: 'calendar-joined-tomorrow',
    startTime: widgetbookUtilityCalendarNow.add(
      const Duration(days: 1, hours: 9),
    ),
    meetingPoint: 'Sea Face Social run',
    notes: 'Meet by the Bandra promenade entrance.',
    distanceKm: 5,
    bookedCount: 9,
  ),
  _calendarEvent(
    id: 'calendar-cancelled',
    startTime: widgetbookUtilityCalendarNow.add(
      const Duration(days: 3, hours: 11),
    ),
    meetingPoint: 'Rain check coffee walk',
    notes: 'Cancelled by the host after weather warnings.',
    distanceKm: 3,
    bookedCount: 8,
    status: EventLifecycleStatus.cancelled,
  ),
  _calendarEvent(
    id: 'calendar-past',
    startTime: widgetbookUtilityCalendarNow.subtract(
      const Duration(days: 3, hours: 2),
    ),
    meetingPoint: 'Past Sunday loop',
    notes: 'Completed last weekend.',
    distanceKm: 7,
    bookedCount: 11,
  ),
];

final _calendarSavedEvents = <Event>[
  _calendarEvent(
    id: 'calendar-saved-only',
    startTime: widgetbookUtilityCalendarNow.add(
      const Duration(days: 5, hours: 10),
    ),
    meetingPoint: 'Saved supper club',
    notes: 'Bookmark-only state for the agenda badge.',
    distanceKm: 0,
    bookedCount: 10,
    priceInPaise: 120000,
  ),
];

const _calendarOrganizerNames = {'design-club': 'Sea Face Social'};

@widgetbook.UseCase(
  name: 'Screen states',
  type: CalendarScreen,
  path: '[P3 utility surfaces]/Calendar',
)
Widget calendarScreenStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'CalendarScreen',
    contractId: 'screen.calendar.home',
    children: [
      WidgetbookPageStateCard(
        label: 'auth loading',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            uidValue: const AsyncLoading<String?>(),
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'signed out empty',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            uidValue: const AsyncData<String?>(null),
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'events loading',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            signedUpEventsValue: const AsyncLoading<List<Event>>(),
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'events error',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            signedUpEventsValue: AsyncError<List<Event>>(
              StateError('Booked events failed'),
              StackTrace.empty,
            ),
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty planned events',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            signedUpEventsValue: const AsyncData<List<Event>>([]),
            savedEventsValue: const AsyncData<List<Event>>([]),
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'club names loading',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            organizerNamesValue: const AsyncLoading<Map<String, String>>(),
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'club names error',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            organizerNamesValue: AsyncError<Map<String, String>>(
              StateError('Club names failed'),
              StackTrace.empty,
            ),
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'joined saved cancelled',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'month',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            child: CalendarScreen(
              referenceNow: widgetbookUtilityCalendarNow,
              initialExpanded: true,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'picked day gone by',
        child: WidgetbookUtilityDeviceFrame(
          child: _CalendarScope(
            child: CalendarScreen(
              referenceNow: widgetbookUtilityCalendarNow,
              initialSelectedDate: _calendarJoinedEvents
                  .firstWhere(
                    (event) =>
                        event.startTime.isBefore(widgetbookUtilityCalendarNow),
                  )
                  .startTime,
              initialExpanded: true,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'text scale 2.0',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookMediaOverride(
            textScaler: const TextScaler.linear(2),
            child: _CalendarScope(
              child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'reduced motion',
        child: WidgetbookUtilityDeviceFrame(
          child: WidgetbookMediaOverride(
            disableAnimations: true,
            child: _CalendarScope(
              child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'dark theme',
        child: Theme(
          data: AppTheme.dark,
          child: WidgetbookUtilityDeviceFrame(
            child: _CalendarScope(
              child: CalendarScreen(referenceNow: widgetbookUtilityCalendarNow),
            ),
          ),
        ),
      ),
    ],
  );
}

class _CalendarScope extends StatelessWidget {
  const _CalendarScope({
    required this.child,
    this.uidValue,
    this.signedUpEventsValue,
    this.savedEventsValue,
    this.organizerNamesValue,
  });

  final Widget child;
  final AsyncValue<String?>? uidValue;
  final AsyncValue<List<Event>>? signedUpEventsValue;
  final AsyncValue<List<Event>>? savedEventsValue;
  final AsyncValue<Map<String, String>>? organizerNamesValue;

  @override
  Widget build(BuildContext context) {
    final signedUpEvents =
        signedUpEventsValue ?? AsyncData<List<Event>>(_calendarJoinedEvents);
    final savedEvents =
        savedEventsValue ?? AsyncData<List<Event>>(_calendarSavedEvents);
    final lookupEvents = [
      ...?signedUpEvents.asData?.value,
      ...?savedEvents.asData?.value,
    ];
    final organizerQuery = OrganizerNameLookupQuery(
      lookupEvents.map((event) => event.organizerId),
    );

    return WidgetbookFixtureScope(
      overrides: [
        uidProvider.overrideWithValue(
          uidValue ?? const AsyncData<String?>(widgetbookUtilityViewerUid),
        ),
        watchSignedUpEventCardsProvider(
          widgetbookUtilityViewerUid,
        ).overrideWithValue(_cardsAsync(signedUpEvents)),
        watchSavedEventCardsProvider(
          widgetbookUtilityViewerUid,
        ).overrideWithValue(_cardsAsync(savedEvents)),
        watchAttendedEventCardsProvider(
          widgetbookUtilityViewerUid,
        ).overrideWithValue(const AsyncData(<GuestEventCard>[])),
        if (organizerQuery.organizerIds.isNotEmpty)
          organizerNameLookupProvider(organizerQuery).overrideWithValue(
            organizerNamesValue ??
                const AsyncData<Map<String, String>>(_calendarOrganizerNames),
          ),
      ],
      child: child,
    );
  }
}

Event _calendarEvent({
  required String id,
  required DateTime startTime,
  required String meetingPoint,
  required String notes,
  required double distanceKm,
  required int bookedCount,
  int priceInPaise = 0,
  EventLifecycleStatus status = EventLifecycleStatus.active,
}) {
  return UtilitySurfaceFixtures.eventFixture(
    id: id,
    meetingPoint: meetingPoint,
    notes: notes,
    latitude: 19.0676,
    longitude: 72.8227,
  ).copyWith(
    startTime: startTime,
    endTime: startTime.add(const Duration(hours: 1, minutes: 30)),
    distanceKm: distanceKm,
    bookedCount: bookedCount,
    priceInPaise: priceInPaise,
    status: status,
  );
}

/// The guest event cards a fixture's events would carry.
AsyncValue<List<GuestEventCard>> _cardsAsync(AsyncValue<List<Event>> events) =>
    switch (events) {
      AsyncData(:final value) => AsyncData(guestEventCardsOf(value)),
      AsyncError(:final error, :final stackTrace) => AsyncError(
        error,
        stackTrace,
      ),
      _ => const AsyncLoading(),
    };

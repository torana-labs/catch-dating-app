import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_bookings/data/event_attendee_repository.dart';
import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_host_app/live/assistance/event_assistance_break_form.dart';
import 'package:catch_host_app/live/assistance/event_assistance_break_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_breaks_section.dart';
import 'package:catch_live/data/event_assistance_participation_repository.dart';
import 'package:catch_live/domain/event_assistance_participation.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import 'event_assistance_preview_repositories.dart' show previewUnconfirmed;

// Guests who step out of a night that moves: Tara is on a break.

const _path = '[P1 product surfaces]/Event Success assistance';

final _event = HostOperationsFixtures.event(
  id: 'breaks-preview',
  organizer: HostOperationsFixtures.primaryOrganizer,
  start: DateTime(2026, 11, 8, 18, 30),
  bookedCount: 2,
  checkedInCount: 2,
  capacityLimit: 12,
);

EventAttendee _guest(String id, String name) => EventAttendee(
  id: id,
  eventId: _event.id,
  organizerId: _event.organizerId,
  displayName: name,
  searchName: name.toLowerCase(),
  source: EventAttendeeSource.hostImport,
  status: EventAttendeeStatus.checkedIn,
  createdAt: DateTime(2026, 11),
  updatedAt: DateTime(2026, 11),
);

final _guests = [
  _guest('guest-1', 'Tara Menon'),
  _guest('guest-2', 'Rhea Kapoor'),
];

@widgetbook.UseCase(
  name: 'A guest on a break',
  type: EventAssistanceBreaksSection,
  path: _path,
)
Widget eventAssistanceBreaksSectionUseCase(BuildContext context) => _preview(
  CatchPageBody.screen(
    // Watches the guest list, as the live tools screen does.
    child: Consumer(
      builder: (_, ref, _) => EventAssistanceBreaksSection(
        event: _event,
        attendees: ref.watch(watchEventAttendeesProvider(_event.id)),
      ),
    ),
  ),
);

@widgetbook.UseCase(
  name: 'Here, on a break or gone home',
  type: EventAssistanceBreakSheet,
  path: _path,
)
Widget eventAssistanceBreakSheetUseCase(BuildContext context) => _sheet();

@widgetbook.UseCase(
  name: 'The choices for one guest',
  type: EventAssistanceBreakForm,
  path: _path,
)
Widget eventAssistanceBreakFormUseCase(BuildContext context) => _sheet();

Widget _sheet() => _preview(
  Align(
    alignment: Alignment.bottomCenter,
    child: EventAssistanceBreakSheet(
      scope: EventAssistanceGuestScope(
        organizerId: _event.organizerId,
        eventId: _event.id,
        attendeeId: 'guest-1',
      ),
      guestName: 'Tara Menon',
    ),
  ),
);

Widget _preview(Widget child) => ProviderScope(
  overrides: [
    uidProvider.overrideWith((ref) => Stream.value('host-1')),
    watchEventAttendeesProvider(
      _event.id,
    ).overrideWith((ref) => Stream.value(_guests)),
    eventAssistanceParticipationRepositoryProvider.overrideWithValue(
      _BreaksRepository(),
    ),
  ],
  child: child,
);

/// Tara is on a break until the second stop. Saving is never confirmed, so
/// the retry can be seen; nothing leaves the gallery.
class _BreaksRepository implements EventAssistanceParticipationRepository {
  static const _onBreak = EventAssistanceParticipation.onBreak(
    resumeAtUnit: 'itinerary:gearbox',
  );

  @override
  Future<EventAssistanceParticipationView> fetch(
    EventAssistanceGuestScope scope,
  ) async => EventAssistanceParticipationResult.fromCallableData({
    'outcome': 'read',
    'operationRevision': null,
    'view': {
      'context': scope.context,
      'attendeeId': scope.attendeeId,
      'serverTime': 1788790000000,
      'sourceHash': 'a' * 64,
      'freshness': 'current',
      'revision': 1,
      'episodeId': 'episode:one',
      'participation': _onBreak.toJson(),
      'canChange': true,
      'checkedIn': true,
      'resumeUnits': [
        {'unitId': 'itinerary:canteen', 'label': 'The Canteen'},
        {'unitId': 'itinerary:gearbox', 'label': 'Gearbox Tavern'},
      ],
    },
  }, expectedScope: scope).view;

  @override
  Future<EventAssistanceParticipationResult> apply(
    EventAssistanceParticipationChange change,
  ) async => throw previewUnconfirmed;

  @override
  Future<Map<String, EventAssistanceParticipation>> fetchAway({
    required String organizerId,
    required String eventId,
    required List<String> attendeeIds,
  }) async => const {'guest-1': _onBreak};
}

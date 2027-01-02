// The pages an event opens onto: who can see it, the plan, sharing, where
// guests come from, the door, close-out, reviews and the rehearsal. Each
// capture draws the route's own screen on one busy night.

import 'dart:async';
import 'dart:io';

import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_events/domain/event_constraints.dart';
import 'package:catch_events/domain/event_invite_link.dart';
import 'package:catch_events/domain/event_policy.dart';
import 'package:catch_events/domain/event_private_access.dart';
import 'package:catch_events/domain/event_venue_session.dart';
import 'package:catch_host_app/events/access/check_in_qr_section.dart';
import 'package:catch_host_app/events/access/door_poster_sheet.dart';
import 'package:catch_host_app/events/access/event_door_screen.dart';
import 'package:catch_host_app/events/access/event_guest_sources_screen.dart';
import 'package:catch_host_app/events/access/event_share_screen.dart';
import 'package:catch_host_app/events/event_close_out_controller.dart';
import 'package:catch_host_app/events/event_close_out_screen.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_plan_controller.dart';
import 'package:catch_host_app/events/event_plan_screen.dart';
import 'package:catch_host_app/events/event_plan_state.dart';
import 'package:catch_host_app/events/event_publish_controller.dart';
import 'package:catch_host_app/events/event_publish_screen.dart';
import 'package:catch_host_app/events/event_publish_state.dart';
import 'package:catch_host_app/events/host_event_manage_controller.dart';
import 'package:catch_host_app/events/rehearsal_controller.dart';
import 'package:catch_host_app/events/rehearsal_screen.dart';
import 'package:catch_host_app/events/rehearsal_state.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_host_app/events/widgets/event_guest_options_section.dart';
import 'package:catch_host_app/insights/host_event_reviews_screen.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/data/event_assistance_group_staff_repository.dart';
import 'package:catch_live/data/event_rehearsal_repository.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_live/domain/event_assistance_group_staff.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_organizers/data/host_event_staff_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_organizers/domain/organizer_authority.dart';
import 'package:catch_platform/cache/app_clock.dart';
import 'package:catch_reviews/data/reviews_repository.dart';
import 'package:catch_reviews/domain/review.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/events/events_fixtures.dart' as events_fixtures;

const _title = 'The Long Monsoon Trivia Championship and Late Supper';
const _guestNames = [
  'Aanya Raghunathan-Sharma',
  'Dev Patel',
  'Rhea Kapoor',
  'Sameer Shah',
  'Lakshmi Venkataraman Subramaniam',
  'Nikhil Rao',
  'Zoya Merchant',
  'Ishaan Bose',
  'Meera Iyer',
  'Kabir Rao',
  'Tara Bhattacharya',
  'Neel Verma',
];

final _event = events_fixtures.tonightEvent.copyWith(
  name: _title,
  capacityLimit: 220,
  bookedCount: 184,
  waitlistedCount: 27,
);
final _organizer = HostOperationsFixtures.primaryOrganizer.copyWith(
  id: events_fixtures.eventsOrganizerId,
);
const _request = events_fixtures.eventsRequest;

List<Object> _hostOverrides() =>
    hostShellCaptureOverrides(HostOperationsFixtures.hostUid);

Future<void> _press(WidgetTester tester, Finder control) async {
  await tester.ensureVisible(control);
  await tester.pump();
  await tester.tap(control);
  await pumpFeatureUi(tester);
}

class _Uncopied extends Fake implements HostEventManageActions {
  @override
  Future<String> copyInviteLink({
    required Event event,
    required String inviteCode,
    required EventInviteLink link,
  }) async => throw StateError('Nothing was copied');
}

class _Unending extends Fake implements EventRehearsalRepository {
  @override
  Future<EventRehearsalBootstrap> complete(String sessionId) async =>
      throw StateError('The rehearsal could not end');
}

// ---- Who can see it -------------------------------------------------------

List<Object> _publish(HostEventPublishState state) => [
  ..._hostOverrides(),
  hostEventPublishControllerProvider(_request).overrideWithValue(state),
];

// ---- The plan -------------------------------------------------------------

/// Fills in the tournament's settings and shows them.
Future<void> _startFromTournament(WidgetTester tester) async {
  await _showGuestOptions(tester);
  final preset = find.byKey(const ValueKey('event-run-preset-tournament'));
  await tester.ensureVisible(preset);
  await tester.tap(preset);
  await pumpFeatureUi(tester);
}

Future<void> _showGuestOptions(WidgetTester tester) async {
  await tester.scrollUntilVisible(
    find.byType(HostEventGuestOptionsSection),
    300,
    scrollable: findVerticalScrollable(
      within: find.byType(HostEventPlanScreen),
    ),
  );
  await pumpFeatureUi(tester);
}

HostEventPlanState _planState() {
  final ready = events_fixtures.planReady();
  return HostEventPlanState(
    status: HostEventPlanStatus.ready,
    eventTitle: _title,
    plan: ready.plan,
    profile: ready.profile,
    format: ready.format,
    formatLabel: ready.formatLabel,
    playbookTitle: ready.playbookTitle,
    steps: ready.steps,
    unitKind: ready.unitKind,
    unitSize: ready.unitSize,
    unitCount: 36,
    options: ready.options,
    editable: true,
    stepsEditable: true,
    capacityMin: 24,
    capacityMax: 240,
    targetAttendees: 184,
    layoutId: 'main-room',
    organizerId: events_fixtures.eventsOrganizerId,
  );
}

List<Object> _plan(HostEventPlanState state) => [
  ..._hostOverrides(),
  hostEventPlanControllerProvider(_request).overrideWithValue(state),
  watchOrganizerEventSuccessLayoutsProvider(
    events_fixtures.eventsOrganizerId,
  ).overrideWithValue(
    AsyncData([
      EventSuccessLayout.parametric(
        layoutId: 'main-room',
        label: 'Main room, 36 tables of six',
        shape: EventSuccessLayoutShape.round,
        unitCount: 36,
        unitCapacity: 6,
        columnCount: 6,
      ),
    ]),
  ),
];

// ---- Sharing --------------------------------------------------------------

final _invitedEvent = HostOperationsFixtures.privateEvent.copyWith(
  id: _request.eventId,
  organizerId: _request.organizerId,
  name: _title,
);

final _inviteLinks = [
  for (final (index, (label, opened, booked, off)) in const [
    ('Instagram bio', 1420, 112, false),
    ('Alumni WhatsApp group, batch of 2016', 264, 37, false),
    ('Cafe counter QR', 138, 14, false),
    ('Quiz league captains', 96, 31, false),
    ('Company newsletter', 402, 9, true),
    ('Last season’s regulars', 188, 64, false),
  ].indexed)
    HostOperationsFixtures.inviteLinks.first.copyWith(
      id: 'link-$index',
      eventId: _request.eventId,
      organizerId: _request.organizerId,
      label: label,
      openCount: opened,
      requestCount: booked,
      confirmedCount: booked,
      createdAt: events_fixtures.eventsNow.subtract(Duration(days: index)),
      disabledAt: off ? events_fixtures.eventsNow : null,
    ),
];

List<Object> _share(
  AsyncValue<Event?> event, {
  List<EventInviteLink> links = const [],
}) => [
  ..._hostOverrides(),
  watchEventProvider(_request.eventId).overrideWithValue(event),
  watchEventPrivateAccessProvider(_request.eventId).overrideWithValue(
    AsyncData<EventPrivateAccess?>(HostOperationsFixtures.privateAccess),
  ),
  watchEventInviteLinksProvider(
    _request.eventId,
  ).overrideWithValue(AsyncData(links)),
];

// ---- Where guests come from ----------------------------------------------

/// An organizer whose page is public, so its events can take bookings.
final _publicOrganizer = _organizer.copyWith(
  appVisibility: OrganizerAppVisibility.discoverable,
  publicPage: OrganizerPublicPage.fromJson(const {
    'publishStatus': 'published',
    'indexStatus': 'indexReady',
    'canonicalPath': '/riverside-social',
  }),
);

/// The same event while it takes bookings, and with the host approving each
/// guest, which keeps booking closed.
final _bookableEvent = _event.copyWith(
  eventPolicy: EventPolicyBundle.openEvent(
    capacityLimit: _event.capacityLimit,
    basePriceInPaise: _event.priceInPaise,
  ),
  constraints: const EventConstraints(),
  publicRegistrationEnabled: true,
  publicRegistrationMode: _event.priceInPaise == 0
      ? EventPublicRegistrationMode.free
      : EventPublicRegistrationMode.paid,
);
final _approvalEvent = _event.copyWith(
  eventPolicy: EventPolicyBundle.requestToJoinEvent(
    capacityLimit: _event.capacityLimit,
    basePriceInPaise: _event.priceInPaise,
  ),
  constraints: const EventConstraints(),
);

/// The page on the day before the event, or [now].
List<Object> _sources(AsyncValue<Event?> event, {DateTime? now}) => [
  ..._hostOverrides(),
  appClockProvider.overrideWithValue(
    AppClock.custom(
      () => now ?? _event.startTime.subtract(const Duration(days: 1)),
    ),
  ),
  watchEventProvider(_request.eventId).overrideWithValue(event),
  watchOrganizerProvider(
    _request.organizerId,
  ).overrideWithValue(AsyncData<Organizer?>(_publicOrganizer)),
];

const _lumaCapabilities = HostProviderCapabilities(
  fileImport: true,
  eventList: true,
  rosterIdentity: true,
  registrationStatus: true,
  providerCheckIn: false,
  orderAmount: false,
  refundStatus: false,
  referralCode: false,
  webhooks: false,
  writeBookings: false,
);

/// Update now fails, as without the internet.
class _OfflineRoster extends Fake implements HostOperationalRosterController {
  @override
  Future<HostProviderSyncResult> syncProvider({
    required String organizerId,
    required String eventId,
    required String clientOperationId,
  }) => Future.error(const SocketException('offline'));
}

HostProviderSetup _lumaSetup({required bool connected}) => HostProviderSetup(
  organizerId: _request.organizerId,
  eventId: _request.eventId,
  providers: const [
    HostProviderCatalogEntry(
      provider: ExternalBookingProvider.luma,
      displayName: 'Luma',
      adapterClass: 'luma',
      availability: HostProviderAvailability.available,
      importSupport: HostProviderImportSupport.verified,
      connectionMethod: 'apiKey',
      capabilities: _lumaCapabilities,
      requirement: 'Connect your calendar to sync its guest list.',
    ),
  ],
  connections: [
    if (connected)
      const HostProviderConnection(
        connectionId: 'preview-connection',
        status: 'active',
        externalAccountId: 'preview-calendar',
        externalAccountName: 'Preview calendar',
        capabilities: _lumaCapabilities,
        revision: 1,
        lastHealthSyncAt: null,
        lastSuccessfulSyncAt: null,
      ),
  ],
  mapping: connected
      ? const HostProviderEventMapping(
          mappingId: 'preview-mapping',
          connectionId: 'preview-connection',
          externalEventId: 'preview-external-event',
          status: 'active',
          revision: 1,
          lastSyncAt: null,
          lastSuccessfulSyncAt: null,
          lastSyncStatus: 'pending',
          lastSyncRunId: null,
        )
      : null,
);

/// Booked on another site, whose guest list can be connected or is.
List<Object> _lumaSources({required bool connected}) => [
  ..._sources(
    AsyncData<Event?>(
      _event.copyWith(
        eventOrigin: const EventOrigin(
          mode: EventOriginMode.externalCompanion,
          bookingAuthority: EventBookingAuthority.external,
          rosterAuthority: EventRosterAuthority.hostImport,
          provider: ExternalBookingProvider.luma,
        ),
      ),
    ),
  ),
  hostProviderSetupProvider(
    _request.organizerId,
    _request.eventId,
  ).overrideWith((ref) => Stream.value(_lumaSetup(connected: connected))),
  hostOperationalRosterControllerProvider.overrideWithValue(_OfflineRoster()),
];

/// Run outside the app, with the page guests check in on.
final _checkInEvent = _event.copyWith(
  eventOrigin: const EventOrigin(
    mode: EventOriginMode.externalCompanion,
    bookingAuthority: EventBookingAuthority.external,
    rosterAuthority: EventRosterAuthority.hostImport,
    provider: ExternalBookingProvider.generic,
  ),
  runtimeAccess: const EventRuntimeAccess(
    enabled: true,
    publicRuntimeId: 'runtime_123456789012345678901234',
    walkInPolicy: EventRuntimeWalkInPolicy.deny,
    termsVersion: 'event-runtime-v1',
  ),
);

List<Object> _checkInSources() => [
  ..._sources(AsyncData<Event?>(_checkInEvent), now: _checkInEvent.startTime),
  hostProviderSetupProvider(
    _checkInEvent.organizerId,
    _checkInEvent.id,
  ).overrideWith(
    (ref) => Stream.value(
      HostProviderSetup(
        organizerId: _checkInEvent.organizerId,
        eventId: _checkInEvent.id,
        providers: hostProviderCatalog,
        connections: const [],
        mapping: null,
      ),
    ),
  ),
  eventVenueSessionProvider(_checkInEvent.id).overrideWith(
    (ref) => Stream.value(
      EventVenueSession(
        eventId: _checkInEvent.id,
        venueSessionToken: 'a' * 64,
        expiresAtMillis: 2000,
        refreshAfterMillis: 1000,
      ),
    ),
  ),
];

Future<void> _updateGuests(WidgetTester tester) async {
  await tester.ensureVisible(find.text('Update now'));
  await pumpFeatureUi(tester);
  await tester.tap(find.text('Update now'));
  await pumpFeatureUi(tester);
}

Future<void> _showCheckInCode(WidgetTester tester) async {
  // At large text it starts below the screen.
  final row = find.byKey(
    const ValueKey('host-event-check-in-qr'),
    skipOffstage: false,
  );
  await tester.ensureVisible(row);
  await pumpFeatureUi(tester);
  await tester.tap(row);
  await pumpFeatureUi(tester);
}

Future<void> _openDoorPoster(WidgetTester tester) async {
  await _showCheckInCode(tester);
  final button = find.byKey(const ValueKey('host_event_door_poster'));
  await tester.ensureVisible(button);
  await tester.tap(button);
  await pumpFeatureUi(tester);
}

/// The poster opens over the check-in sheet, so both close.
Future<void> _closeDoorPoster(WidgetTester tester) async {
  await _closeSheetOf<HostDoorPoster>(tester);
  await _closeSheetOf<HostEventCheckInQrSheet>(tester);
}

/// Closes the sheet that shows a [T].
Future<void> _closeSheetOf<T extends Widget>(WidgetTester tester) async {
  Navigator.of(tester.element(find.byType(T))).pop();
  await pumpFeatureUi(tester);
}

// ---- The door -------------------------------------------------------------

/// Serves one fixed staff list, one that never arrives, or a failure.
class _DoorStaff extends Fake implements HostEventStaffRepository {
  _DoorStaff(this._list);

  final Future<HostEventStaffList> Function() _list;

  @override
  Future<HostEventStaffList> listStaff({
    required String organizerId,
    required String eventId,
  }) => _list();
}

List<Object> _door(
  Future<HostEventStaffList> Function() list, {
  Event? event,
}) => [
  ..._hostOverrides(),
  hostEventStaffRepositoryProvider.overrideWithValue(_DoorStaff(list)),
  watchEventProvider(
    _request.eventId,
  ).overrideWithValue(AsyncData(event ?? events_fixtures.tonightEvent)),
  watchOrganizerProvider(
    _request.organizerId,
  ).overrideWithValue(AsyncData<Organizer?>(_organizer)),
];

HostEventStaffList _doorStaff() => HostEventStaffList(
  eventId: _request.eventId,
  members: [
    for (final (index, name) in _guestNames.take(8).indexed)
      HostEventStaffMember(
        uid: 'staff-$index',
        displayName: name,
        phoneLastFour: '${4210 + index}',
        status: switch (index) {
          5 => HostEventStaffStatus.expired,
          6 => HostEventStaffStatus.revoked,
          _ => HostEventStaffStatus.active,
        },
        expiresAt: events_fixtures.eventsDoors.add(const Duration(hours: 6)),
        revision: 1,
      ),
  ],
);

/// The same event as a run, which moves: its access screen also has group staff.
List<Object> _runDoor() {
  final event = events_fixtures.tonightEvent.copyWith(
    eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.socialRun),
  );
  return [
    ..._door(() async => _doorStaff(), event: event),
    appClockProvider.overrideWithValue(
      AppClock.custom(() => events_fixtures.eventsDoors),
    ),
    eventGroupStaffProvider(
      organizerId: _request.organizerId,
      eventId: _request.eventId,
    ).overrideWithValue(
      AsyncData([
        for (final (index, duty) in const [
          AssistanceGroupDuty.lead,
          AssistanceGroupDuty.sweep,
        ].indexed)
          EventGroupStaffDuty(
            uid: 'staff-$index',
            displayName: _guestNames[index],
            groupId: 'event:whole',
            duty: duty,
            expiresAt: event.endTime
                .add(const Duration(hours: 1))
                .millisecondsSinceEpoch,
          ),
      ]),
    ),
  ];
}

Future<void> _openAdd(WidgetTester tester, String key) async {
  final add = find.byKey(ValueKey<String>(key));
  await tester.ensureVisible(add);
  await pumpFeatureUi(tester);
  await tester.tap(add);
  await pumpFeatureUi(tester);
}

// ---- Close-out ------------------------------------------------------------

HostEventCloseOutState _closeOutState({required bool allChecked}) =>
    HostEventCloseOutState(
      status: HostEventCloseOutStatus.ready,
      eventTitle: _title,
      organizerId: _request.organizerId,
      came: allChecked ? 184 : 172,
      booked: 184,
      unchecked: [
        if (!allChecked)
          for (final (index, name) in _guestNames.indexed)
            events_fixtures.eventsAttendee('left-$index', name),
      ],
    );

List<Object> _closeOut(HostEventCloseOutState state) => [
  ..._hostOverrides(),
  hostEventCloseOutControllerProvider(_request).overrideWithValue(state),
];

// ---- Reviews --------------------------------------------------------------

const _longComment =
    'Came alone, left with a team for next week. The food round was '
    'brilliant, and nobody minded that the last round ran twenty minutes '
    'over.';

const _comments = [
  _longComment,
  'Great host and a good crowd. It got loud by round two.',
  'Best quiz night in the city.',
  'Will be back.',
  'The tables were a little close together, but everyone made room.',
  'Loved the music round.',
];

final _reviews = [
  for (final (index, name) in _guestNames.indexed)
    Review(
      id: 'review-$index',
      organizerId: _request.organizerId,
      eventId: _request.eventId,
      reviewerName: name,
      rating: 5 - index % 3,
      comment: _comments[index % _comments.length],
      createdAt: events_fixtures.eventsDoors.subtract(Duration(hours: index)),
      ownerResponse: index != 1
          ? null
          : ReviewOwnerResponse(
              hostUserId: HostOperationsFixtures.hostUid,
              hostName: 'Meher',
              message: 'Thank you. We are adding two speakers for next time.',
              createdAt: events_fixtures.eventsDoors,
              updatedAt: events_fixtures.eventsDoors,
            ),
    ),
];

List<Object> _reviewed(AsyncValue<List<Review>> reviews) => [
  ..._hostOverrides(),
  watchReviewsForEventProvider(_request.eventId).overrideWithValue(reviews),
];

// ---- The rehearsal --------------------------------------------------------

List<Object> _rehearsal(HostRehearsalState state) => [
  ..._hostOverrides(),
  hostRehearsalControllerProvider('capture-rehearsal').overrideWithValue(state),
];

final hostEventPageCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_event_publication',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(
      const HostEventPublishState(
        status: HostEventPublishStatus.ready,
        eventTitle: _title,
        published: true,
        setupRevision: 3,
        bookingMode: HostEventBookingMode.followersFirst,
      ),
    ),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_publication_team_only',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(
      const HostEventPublishState(
        status: HostEventPublishStatus.ready,
        eventTitle: _title,
        setupRevision: 2,
      ),
    ),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_publication_locked',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(
      const HostEventPublishState(
        status: HostEventPublishStatus.ready,
        eventTitle: _title,
        setupRevision: 2,
        publishLock: HostEventPublishLock.started,
        bookingLock: HostEventBookingLock.over,
      ),
    ),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_publication_page_hidden',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(
      const HostEventPublishState(
        status: HostEventPublishStatus.ready,
        eventTitle: _title,
        setupRevision: 2,
        publishLock: HostEventPublishLock.organizerPage,
      ),
    ),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_publication_canceled',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(
      const HostEventPublishState(
        status: HostEventPublishStatus.ready,
        eventTitle: _title,
        published: true,
        setupRevision: 5,
        bookingLock: HostEventBookingLock.canceled,
      ),
    ),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_publication_missing',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(
      const HostEventPublishState(
        status: HostEventPublishStatus.missing,
        eventTitle: _title,
      ),
    ),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_publication_loading',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(const HostEventPublishState.loading()),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_publication_error',
    routeIds: const <String>['hostEventPublicationScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _publish(
      HostEventPublishState(
        status: HostEventPublishStatus.error,
        error: StateError('Publication could not load'),
      ),
    ),
    builder: (context) => const HostEventPublishScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(_planState()),
    builder: (context) => const HostEventPlanScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan_tournament',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(_planState()),
    drive: _startFromTournament,
    builder: (context) => const HostEventPlanScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan_running',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(_planState()),
    drive: _showGuestOptions,
    builder: (context) => const HostEventPlanScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan_empty',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(
      const HostEventPlanState(
        status: HostEventPlanStatus.noPlan,
        eventTitle: _title,
      ),
    ),
    builder: (context) => const HostEventPlanScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan_loading',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(const HostEventPlanState.loading()),
    builder: (context) => const HostEventPlanScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan_error',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _plan(
      HostEventPlanState(
        status: HostEventPlanStatus.error,
        error: StateError('Plan could not load'),
      ),
    ),
    builder: (context) => const HostEventPlanScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_share_public',
    routeIds: const <String>['hostEventShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _share(AsyncData<Event?>(_event)),
    builder: (context) => const HostEventShareScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_share_invite_only',
    routeIds: const <String>['hostEventShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _share(
      AsyncData<Event?>(_invitedEvent),
      links: _inviteLinks,
    ),
    builder: (context) => const HostEventShareScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_share_link_sheet',
    routeIds: const <String>['hostEventShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _share(
      AsyncData<Event?>(_invitedEvent),
      links: _inviteLinks,
    ),
    builder: (context) => const HostEventShareScreen(request: _request),
    drive: (tester) => _press(
      tester,
      find.byKey(
        ValueKey<String>('host-event-invite-${_inviteLinks.first.id}'),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_share_copy_failed',
    routeIds: const <String>['hostEventShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._share(AsyncData<Event?>(_invitedEvent), links: _inviteLinks),
      hostEventManageActionsProvider.overrideWithValue(_Uncopied()),
    ],
    builder: (context) => const HostEventShareScreen(request: _request),
    drive: (tester) async {
      await _press(
        tester,
        find.byKey(
          ValueKey<String>('host-event-invite-${_inviteLinks.first.id}'),
        ),
      );
      await _press(
        tester,
        find.byKey(const ValueKey<String>('host-event-invite-copy')),
      );
    },
  ),
  ScreenCaptureEntry(
    id: 'host_event_share_invite_only_empty',
    routeIds: const <String>['hostEventShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _share(AsyncData<Event?>(_invitedEvent)),
    builder: (context) => const HostEventShareScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_share_loading',
    routeIds: const <String>['hostEventShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _share(const AsyncLoading<Event?>()),
    builder: (context) => const HostEventShareScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guest_sources',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sources(AsyncData<Event?>(_bookableEvent)),
    builder: (context) => const HostEventGuestSourcesScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guest_sources_blocked',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sources(AsyncData<Event?>(_approvalEvent)),
    builder: (context) => const HostEventGuestSourcesScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guest_sources_to_connect',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _lumaSources(connected: false),
    builder: (context) => const HostEventGuestSourcesScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guest_sources_update_failed',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _lumaSources(connected: true),
    drive: _updateGuests,
    builder: (context) => const HostEventGuestSourcesScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guest_sources_check_in_qr',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _checkInSources(),
    drive: _showCheckInCode,
    cleanup: _closeSheetOf<HostEventCheckInQrSheet>,
    builder: (context) => const HostEventGuestSourcesScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guest_sources_door_poster',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _checkInSources(),
    drive: _openDoorPoster,
    cleanup: _closeDoorPoster,
    builder: (context) => const HostEventGuestSourcesScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guest_sources_loading',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _sources(const AsyncLoading<Event?>()),
    builder: (context) => const HostEventGuestSourcesScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_door_access',
    routeIds: const <String>['hostEventDoorAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _door(() async => _doorStaff()),
    builder: (context) => const HostEventDoorScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_door_access_groups',
    routeIds: const <String>['hostEventDoorAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _runDoor(),
    builder: (context) => const HostEventDoorScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_door_access_add',
    routeIds: const <String>['hostEventDoorAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _door(() async => _doorStaff()),
    drive: (tester) => _openAdd(tester, 'host-event-staff-add'),
    cleanup: _closeSheetOf<CatchSheet>,
    builder: (context) => const HostEventDoorScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_door_access_add_group',
    routeIds: const <String>['hostEventDoorAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    includeOverlays: true,
    providerOverrides: _runDoor(),
    drive: (tester) => _openAdd(tester, 'group-duty.add'),
    cleanup: _closeSheetOf<CatchSheet>,
    builder: (context) => const HostEventDoorScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_door_access_staff_empty',
    routeIds: const <String>['hostEventDoorAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _door(
      () async =>
          HostEventStaffList(eventId: _request.eventId, members: const []),
    ),
    builder: (context) => const HostEventDoorScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_door_access_staff_loading',
    routeIds: const <String>['hostEventDoorAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _door(() => Completer<HostEventStaffList>().future),
    builder: (context) => const HostEventDoorScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_door_access_staff_error',
    routeIds: const <String>['hostEventDoorAccessScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _door(
      () async => throw StateError('Door staff could not load'),
    ),
    builder: (context) => const HostEventDoorScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_close_out',
    routeIds: const <String>['hostEventCloseOutScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _closeOut(_closeOutState(allChecked: false)),
    builder: (context) => const HostEventCloseOutScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_close_out_all_checked_empty',
    routeIds: const <String>['hostEventCloseOutScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _closeOut(_closeOutState(allChecked: true)),
    builder: (context) => const HostEventCloseOutScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_close_out_loading',
    routeIds: const <String>['hostEventCloseOutScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _closeOut(const HostEventCloseOutState.loading()),
    builder: (context) => const HostEventCloseOutScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_close_out_error',
    routeIds: const <String>['hostEventCloseOutScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _closeOut(
      HostEventCloseOutState(
        status: HostEventCloseOutStatus.error,
        error: StateError('Close-out could not load'),
      ),
    ),
    builder: (context) => const HostEventCloseOutScreen(request: _request),
  ),
  ScreenCaptureEntry(
    id: 'host_event_reviews',
    routeIds: const <String>['hostEventReviewsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _reviewed(AsyncData(_reviews)),
    builder: (context) =>
        const HostEventReviewsScreen(eventId: 'trivia', eventTitle: _title),
  ),
  ScreenCaptureEntry(
    id: 'host_event_reviews_empty',
    routeIds: const <String>['hostEventReviewsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _reviewed(const AsyncData(<Review>[])),
    builder: (context) =>
        const HostEventReviewsScreen(eventId: 'trivia', eventTitle: _title),
  ),
  ScreenCaptureEntry(
    id: 'host_event_reviews_loading',
    routeIds: const <String>['hostEventReviewsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _reviewed(const AsyncLoading<List<Review>>()),
    builder: (context) =>
        const HostEventReviewsScreen(eventId: 'trivia', eventTitle: _title),
  ),
  ScreenCaptureEntry(
    id: 'host_event_reviews_error',
    routeIds: const <String>['hostEventReviewsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _reviewed(
      AsyncError<List<Review>>(
        StateError('Reviews could not load'),
        StackTrace.empty,
      ),
    ),
    builder: (context) =>
        const HostEventReviewsScreen(eventId: 'trivia', eventTitle: _title),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_end_failed',
    routeIds: const <String>['hostEventRehearsalScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._rehearsal(events_fixtures.rehearsalReady()),
      eventRehearsalRepositoryProvider.overrideWithValue(_Unending()),
    ],
    builder: (context) => const HostRehearsalScreen(
      organizerId: events_fixtures.eventsOrganizerId,
      sessionId: 'capture-rehearsal',
    ),
    drive: (tester) => _press(tester, find.text('End rehearsal')),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_ended',
    routeIds: const <String>['hostEventRehearsalScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rehearsal(
      const HostRehearsalState(
        status: HostRehearsalStatus.ended,
        title: _title,
        guests: 6,
      ),
    ),
    builder: (context) => const HostRehearsalScreen(
      organizerId: events_fixtures.eventsOrganizerId,
      sessionId: 'capture-rehearsal',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_loading',
    routeIds: const <String>['hostEventRehearsalScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rehearsal(const HostRehearsalState.loading()),
    builder: (context) => const HostRehearsalScreen(
      organizerId: events_fixtures.eventsOrganizerId,
      sessionId: 'capture-rehearsal',
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_error',
    routeIds: const <String>['hostEventRehearsalScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _rehearsal(
      HostRehearsalState(
        status: HostRehearsalStatus.error,
        error: StateError('Rehearsal could not load'),
      ),
    ),
    builder: (context) => const HostRehearsalScreen(
      organizerId: events_fixtures.eventsOrganizerId,
      sessionId: 'capture-rehearsal',
    ),
  ),
];

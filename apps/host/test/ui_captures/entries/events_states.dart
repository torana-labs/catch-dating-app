// Empty, loading and failed states of the Host event, create and door screens:
// each entry draws the route's own screen with one read still waiting, refused,
// or answered with nothing.

import 'dart:async';

import 'package:catch_account/data/auth_repository.dart';
import 'package:catch_audience/data/host_provider_repository.dart';
import 'package:catch_events/data/event_repository.dart';
import 'package:catch_events/data/private_event_setup_repository.dart';
import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/create/create_route_screen.dart';
import 'package:catch_host_app/door/door_controller.dart';
import 'package:catch_host_app/door/door_state.dart';
import 'package:catch_host_app/events/access/event_share_screen.dart';
import 'package:catch_host_app/events/event_close_out_controller.dart';
import 'package:catch_host_app/events/event_close_out_screen.dart';
import 'package:catch_host_app/events/event_close_out_state.dart';
import 'package:catch_host_app/events/event_guests_controller.dart';
import 'package:catch_host_app/events/event_guests_state.dart';
import 'package:catch_host_app/events/event_plan_controller.dart';
import 'package:catch_host_app/events/event_plan_screen.dart';
import 'package:catch_host_app/events/event_plan_state.dart';
import 'package:catch_host_app/events/event_workspace_controller.dart';
import 'package:catch_host_app/events/event_workspace_screen.dart';
import 'package:catch_host_app/events/event_workspace_state.dart';
import 'package:catch_host_app/events/events_controller.dart';
import 'package:catch_host_app/events/events_screen.dart';
import 'package:catch_host_app/events/events_state.dart';
import 'package:catch_host_app/events/host_events_timeline_controller.dart';
import 'package:catch_host_app/events/roster/host_luma_connection_sheet.dart';
import 'package:catch_host_app/events/roster/host_operational_roster_controller.dart';
import 'package:catch_host_app/events/roster/host_roster_insight_filter.dart';
import 'package:catch_host_app/onboarding/onboarding_controller.dart';
import 'package:catch_host_app/onboarding/setup_screen.dart';
import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_live/data/event_success_repository.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_organizers/domain/claimable_organizer.dart';
import 'package:catch_organizers/domain/organizer.dart';
import 'package:catch_pages/event/event_detail_screen.dart';
import 'package:catch_pages/event/event_detail_view_model.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_programmes/data/organizer_program_views_repository.dart';
import 'package:catch_safety/data/organizer_guest_safety_repository.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/events/events_fixtures.dart' as fixtures;
import '../../support/events/guest_labels_fixtures.dart';
import '../shared/door_capture.dart';
import '../shared/host_routed_shell_capture.dart';

final _failure = StateError('The read was refused');

List<Object> _signedIn() => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [HostOperationsFixtures.primaryOrganizer],
    ownedOrganizers: [HostOperationsFixtures.primaryOrganizer],
  ),
];

List<Object> _events(HostEventsState state) => [
  ..._signedIn(),
  hostEventsControllerProvider(
    HostEventsRequest(
      organizerId: HostOperationsFixtures.primaryOrganizer.id,
      now: fixtures.eventsNow,
    ),
  ).overrideWithValue(state),
];

HostRoutedShellCapture _eventsScreen({
  HostEventsView view = HostEventsView.upcoming,
}) => HostRoutedShellCapture(
  initialLocation: '/host/events',
  activeIndex: 1,
  child: HostEventsTabScreen(
    initialOrganizerId: HostOperationsFixtures.primaryOrganizer.id,
    view: view,
    now: fixtures.eventsNow,
  ),
);

final class _NoDrafts extends Fake implements PrivateEventSetupRepository {
  @override
  Stream<HostEventDraftWindow> watchDrafts({
    required String organizerId,
    required DateTime from,
    int limit = 0,
  }) => Stream.value(const HostEventDraftWindow(events: [], hasMore: false));
}

/// The guest's view of an event that is still a draft.
List<Object> _preview(AsyncValue<EventDetailViewModel?> event) => [
  ..._signedIn(),
  eventDetailViewModelProvider(
    'draft-event',
    draftOf: HostOperationsFixtures.primaryOrganizer.id,
  ).overrideWithValue(event),
  fetchOrganizerProvider(
    HostOperationsFixtures.primaryOrganizer.id,
  ).overrideWithValue(AsyncData(HostOperationsFixtures.primaryOrganizer)),
];

AppRoleCapture _previewScreen() => AppRoleCapture(
  role: AppRole.host,
  child: EventDetailScreen(
    enableMapNetworkTiles: false,
    organizerId: HostOperationsFixtures.primaryOrganizer.id,
    eventId: 'draft-event',
  ),
);

/// One event, opened by [uid].
List<Object> _event({
  String uid = HostOperationsFixtures.hostUid,
  HostEventWorkspaceState? workspace,
  HostEventGuestsState? guests,
  AsyncValue<Organizer?>? organizer,
}) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  uidProvider.overrideWithValue(AsyncData<String?>(uid)),
  watchOrganizerProvider(fixtures.eventsOrganizerId).overrideWithValue(
    organizer ??
        AsyncData<Organizer?>(
          HostOperationsFixtures.primaryOrganizer.copyWith(
            id: fixtures.eventsOrganizerId,
          ),
        ),
  ),
  hostEventWorkspaceControllerProvider(
    fixtures.eventsRequest,
  ).overrideWithValue(workspace ?? fixtures.workspaceReady()),
  hostEventGuestsControllerProvider(
    fixtures.eventsRequest,
  ).overrideWithValue(guests ?? fixtures.guestsReady()),
];

HostEventWorkspaceScreen _eventScreen({
  HostEventView view = HostEventView.overview,
}) => HostEventWorkspaceScreen(
  organizerId: fixtures.eventsRequest.organizerId,
  eventId: fixtures.eventsRequest.eventId,
  view: view,
  now: fixtures.eventsNow,
);

Future<void> _openBlocked(WidgetTester tester) async {
  final link = find.byKey(const ValueKey<String>('host-event-guests-blocked'));
  await tester.ensureVisible(link);
  await pumpFeatureUi(tester);
  await tester.tap(link);
  await pumpFeatureUi(tester);
}

/// The outline keeps moving, so this waits for the sheet and not for rest.
Future<void> _openBlockedLoading(WidgetTester tester) async {
  final link = find.byKey(const ValueKey<String>('host-event-guests-blocked'));
  await tester.ensureVisible(link);
  await pumpFeatureUi(tester);
  await tester.tap(link);
  await pumpUntilFound(tester, find.byType(CatchSkeleton));
}

HostEventPlanState _planWithoutSteps() {
  final ready = fixtures.planReady();
  return HostEventPlanState(
    status: HostEventPlanStatus.ready,
    eventTitle: ready.eventTitle,
    plan: ready.plan,
    profile: ready.profile,
    format: ready.format,
    formatLabel: ready.formatLabel,
    playbookTitle: ready.playbookTitle,
    unitKind: ready.unitKind,
    unitSize: ready.unitSize,
    unitCount: ready.unitCount,
    options: ready.options,
    editable: true,
  );
}

class _RefusedCalendar extends Fake implements HostProviderRepository {
  @override
  Future<HostProviderEventChoices> listLumaEvents({
    required String organizerId,
    required String eventId,
    required String apiKey,
  }) async => throw _failure;
}

final eventsStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_events_no_organizer',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
      ...hostOperationsProviderOverrides(
        hostedOrganizers: const [],
        ownedOrganizers: const [],
      ),
    ],
    builder: (context) => _eventsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_nothing_coming',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      HostEventsState(
        status: HostEventsStatus.ready,
        past: [fixtures.pastEvent],
        programs: const [],
      ),
    ),
    builder: (context) => _eventsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_parts_loading',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      HostEventsState(
        status: HostEventsStatus.ready,
        upcoming: fixtures.comingEvents.take(2).toList(),
        draftsLoading: true,
      ),
    ),
    builder: (context) => _eventsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_parts_failed',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      HostEventsState(
        status: HostEventsStatus.ready,
        upcoming: fixtures.comingEvents.take(2).toList(),
        draftsFailed: true,
        programsFailed: true,
      ),
    ),
    builder: (context) => _eventsScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_past_empty',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      HostEventsState(
        status: HostEventsStatus.ready,
        upcoming: fixtures.comingEvents,
        programs: const [],
      ),
    ),
    builder: (context) => _eventsScreen(view: HostEventsView.past),
  ),
  ScreenCaptureEntry(
    id: 'host_events_past_loading',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      HostEventsState(
        status: HostEventsStatus.ready,
        upcoming: fixtures.comingEvents,
        programs: const [],
        historyLoading: true,
      ),
    ),
    builder: (context) => _eventsScreen(view: HostEventsView.past),
  ),
  ScreenCaptureEntry(
    id: 'host_events_past_failed',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _events(
      HostEventsState(
        status: HostEventsStatus.ready,
        upcoming: fixtures.comingEvents,
        programs: const [],
        historyFailed: true,
      ),
    ),
    builder: (context) => _eventsScreen(view: HostEventsView.past),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guests_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      guests: HostEventGuestsState(
        status: HostEventGuestsStatus.ready,
        event: fixtures.tonightEvent.copyWith(
          bookedCount: 0,
          waitlistedCount: 0,
        ),
      ),
    ),
    builder: (context) => _eventScreen(view: HostEventView.guests),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guests_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      guests: const HostEventGuestsState(status: HostEventGuestsStatus.loading),
    ),
    builder: (context) => _eventScreen(view: HostEventView.guests),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guests_error',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      guests: HostEventGuestsState(
        status: HostEventGuestsStatus.error,
        error: _failure,
      ),
    ),
    builder: (context) => _eventScreen(view: HostEventView.guests),
  ),
  ScreenCaptureEntry(
    id: 'host_event_guests_requests_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      guests: HostEventGuestsState(
        status: HostEventGuestsStatus.ready,
        event: fixtures.tonightEvent,
        requests: CatchAsyncState.error(_failure),
        lists: fixtures.guestsReady().lists,
      ),
    ),
    builder: (context) => _eventScreen(view: HostEventView.guests),
    drive: (tester) async {
      await tester.tap(find.text('Asked'));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_event_guests_label_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(guests: labelledGuests()),
    builder: (context) => _eventScreen(view: HostEventView.guests),
    drive: (tester) async {
      await tester.tap(
        find.byKey(const ValueKey<String>('host-roster-label-regular')),
      );
      await pumpFeatureUi(tester);
      await tester.tap(find.text('Cancelled'));
      await pumpFeatureUi(tester);
    },
  ),
  ScreenCaptureEntry(
    id: 'host_event_blocked_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._event(guests: fixtures.guestsReady()),
      organizerGuestBlocksProvider(
        fixtures.eventsOrganizerId,
      ).overrideWithValue(const AsyncValue.data([])),
    ],
    builder: (context) => _eventScreen(view: HostEventView.guests),
    drive: _openBlocked,
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_event_blocked_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._event(guests: fixtures.guestsReady()),
      organizerGuestBlocksProvider(
        fixtures.eventsOrganizerId,
      ).overrideWithValue(const AsyncValue.loading()),
    ],
    builder: (context) => _eventScreen(view: HostEventView.guests),
    drive: _openBlockedLoading,
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_event_blocked_error',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._event(guests: fixtures.guestsReady()),
      organizerGuestBlocksProvider(
        fixtures.eventsOrganizerId,
      ).overrideWithValue(AsyncValue.error(_failure, StackTrace.empty)),
    ],
    builder: (context) => _eventScreen(view: HostEventView.guests),
    drive: _openBlocked,
    includeOverlays: true,
  ),
  ScreenCaptureEntry(
    id: 'host_event_ready_nothing_set',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      workspace: HostEventWorkspaceState(
        status: HostEventWorkspaceStatus.ready,
        event: fixtures.tonightEvent,
        plan: const CatchAsyncState.data(0),
        door: const CatchAsyncState.data([]),
      ),
    ),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_ready_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      workspace: HostEventWorkspaceState(
        status: HostEventWorkspaceStatus.ready,
        event: fixtures.tonightEvent,
      ),
    ),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_ready_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      workspace: HostEventWorkspaceState(
        status: HostEventWorkspaceStatus.ready,
        event: fixtures.tonightEvent,
        plan: CatchAsyncState.error(_failure),
        door: CatchAsyncState.error(_failure),
      ),
    ),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      workspace: const HostEventWorkspaceState.loading(),
    ),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_error',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      workspace: HostEventWorkspaceState(
        status: HostEventWorkspaceStatus.error,
        error: _failure,
      ),
    ),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_gone',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      workspace: const HostEventWorkspaceState(
        status: HostEventWorkspaceStatus.missing,
      ),
    ),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_not_yours',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(uid: HostOperationsFixtures.guestUid),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_access_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _event(
      organizer: AsyncValue.error(_failure, StackTrace.empty),
    ),
    builder: (context) => _eventScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_plan_no_steps',
    routeIds: const <String>['hostEventPlanScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      hostEventPlanControllerProvider(
        fixtures.eventsRequest,
      ).overrideWithValue(_planWithoutSteps()),
      watchOrganizerEventSuccessLayoutsProvider(
        fixtures.eventsOrganizerId,
      ).overrideWithValue(const AsyncData([])),
    ],
    builder: (context) =>
        const HostEventPlanScreen(request: fixtures.eventsRequest),
  ),
  ScreenCaptureEntry(
    id: 'host_event_share_parts_failed',
    routeIds: const <String>['hostEventShareScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      watchEventProvider(fixtures.eventsRequest.eventId).overrideWithValue(
        AsyncData<Event?>(HostOperationsFixtures.privateEvent),
      ),
      watchEventPrivateAccessProvider(
        fixtures.eventsRequest.eventId,
      ).overrideWithValue(AsyncValue.error(_failure, StackTrace.empty)),
      watchEventInviteLinksProvider(
        fixtures.eventsRequest.eventId,
      ).overrideWithValue(AsyncValue.error(_failure, StackTrace.empty)),
    ],
    builder: (context) =>
        const HostEventShareScreen(request: fixtures.eventsRequest),
  ),
  ScreenCaptureEntry(
    id: 'host_event_close_out_parts_failed',
    routeIds: const <String>['hostEventCloseOutScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      hostEventCloseOutControllerProvider(
        fixtures.eventsRequest,
      ).overrideWithValue(
        HostEventCloseOutState(
          status: HostEventCloseOutStatus.ready,
          eventTitle: fixtures.tonightEvent.name,
          came: 28,
          booked: 28,
          closeOutRead: CatchAsyncState.error(_failure),
          reportError: _failure,
        ),
      ),
    ],
    builder: (context) =>
        const HostEventCloseOutScreen(request: fixtures.eventsRequest),
  ),
  ScreenCaptureEntry(
    id: 'host_create_repeat_other_organizer',
    routeIds: const <String>['hostCreateEventScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _signedIn(),
    builder: (context) => CreateRouteScreen(
      organizerId: fixtures.eventsOrganizerId,
      arguments: HostCreateEventRouteArguments(
        initialOrganizer: HostOperationsFixtures.primaryOrganizer,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_calendar_import_empty',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _signedIn(),
    builder: (context) => const HostLumaEventChoiceSheet(
      choices: HostProviderEventChoices(
        calendarName: 'Harbor nights',
        events: [],
        truncated: false,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_calendar_import_error',
    routeIds: const <String>['hostEventGuestSourcesScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      hostProviderRepositoryProvider.overrideWithValue(_RefusedCalendar()),
    ],
    builder: (context) => Consumer(
      builder: (context, ref, _) => HostLumaConnectionSheet(
        organizerId: fixtures.eventsOrganizerId,
        eventId: fixtures.tonightEvent.id,
        controller: ref.watch(hostOperationalRosterControllerProvider),
      ),
    ),
    drive: (tester) async {
      await tester.enterText(find.byType(EditableText), 'harbor-nights-key-1');
      await pumpFeatureUi(tester);
      await tester.tap(find.byType(CatchButton));
      await pumpUntilFound(tester, find.text('Try again'));
    },
  ),
  ScreenCaptureEntry(
    id: 'host_door_label_empty',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ...doorCaptureOverrides(),
      doorControllerProvider(doorEvent.id).overrideWithValue(
        DoorState(
          status: DoorStatus.content,
          label: HostRosterInsightFilter.member,
          filter: DoorFilter.checkedIn,
          guests: labelledDoor().guests,
          event: doorEvent,
        ),
      ),
    ],
    builder: (context) => doorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_door_search_empty',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ...doorCaptureOverrides(),
      doorControllerProvider(doorEvent.id).overrideWithValue(
        DoorState(
          status: DoorStatus.content,
          query: 'Leela',
          guests: labelledDoor().guests,
          event: doorEvent,
        ),
      ),
    ],
    builder: (context) => doorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_door_requests_failed',
    routeIds: const <String>['hostEventRosterScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      ...doorCaptureOverrides(),
      doorControllerProvider(doorEvent.id).overrideWithValue(
        DoorState(
          status: DoorStatus.content,
          filter: DoorFilter.asked,
          requests: CatchAsyncState.error(_failure),
          guests: labelledDoor().guests,
          event: doorEvent,
        ),
      ),
    ],
    builder: (context) => doorCapture(),
  ),
  ScreenCaptureEntry(
    id: 'host_setup_search_empty',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      hostClaimableOrganizersProvider.overrideWith(
        (ref) async => ClaimableOrganizers.none,
      ),
    ],
    builder: (context) => const HostSetupScreen(restoreSavedDraft: false),
  ),
  ScreenCaptureEntry(
    id: 'host_setup_search_loading',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      hostClaimableOrganizersProvider.overrideWith(
        (ref) => Completer<ClaimableOrganizers>().future,
      ),
    ],
    builder: (context) => const HostSetupScreen(restoreSavedDraft: false),
  ),
  ScreenCaptureEntry(
    id: 'host_setup_search_error',
    routeIds: const <String>['hostCreateOrganizerScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: [
      hostClaimableOrganizersProvider.overrideWith(
        (ref) => Future<ClaimableOrganizers>.error(_failure),
      ),
    ],
    builder: (context) => const HostSetupScreen(restoreSavedDraft: false),
  ),
  ScreenCaptureEntry(
    id: 'host_event_preview_empty',
    routeIds: const <String>['hostAppEventDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _preview(const AsyncData<EventDetailViewModel?>(null)),
    builder: (context) => _previewScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_preview_loading',
    routeIds: const <String>['hostAppEventDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _preview(const AsyncLoading<EventDetailViewModel?>()),
    builder: (context) => _previewScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_event_preview_error',
    routeIds: const <String>['hostAppEventDetailScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _preview(
      AsyncError<EventDetailViewModel?>(_failure, StackTrace.empty),
    ),
    builder: (context) => _previewScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_events_nothing_picked_empty',
    routeIds: const <String>['hostEventsScreen'],
    device: CaptureDevice.auditDesktop,
    disableAnimations: true,
    providerOverrides: [
      ..._signedIn(),
      privateEventSetupTimelineRepositoryProvider.overrideWithValue(
        _NoDrafts(),
      ),
      organizerProgramRowsStreamProvider(
        HostOperationsFixtures.primaryOrganizer.id,
      ).overrideWithValue(const AsyncData([])),
    ],
    builder: (context) => HostRoutedShellCapture(
      initialLocation: '/host/events',
      activeIndex: 1,
      child: HostWorkspaceIndexScreen(
        root: Routes.hostEventsScreen,
        uri: Uri(path: Routes.hostEventsScreen.path),
      ),
    ),
  ),
];

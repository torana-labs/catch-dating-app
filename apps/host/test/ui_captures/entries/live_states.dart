// Empty, loading and failed states of the live console, formats and practice:
// each entry draws the route's own screen with one read still waiting, refused,
// or answered with nothing. Parts that need a whole night around them are drawn
// on their own.

import 'package:catch_bookings/domain/event_attendee.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/events/rehearsal_late_join_section.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_draft.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_group_override_round_section.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_draft.dart';
import 'package:catch_host_app/live/assistance/assignments/event_success_rotation_override_round_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_breaks_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_deliveries_provider.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_delivery_queue_sheet.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_history_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_departure_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_group_roster_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_help_queue_section.dart';
import 'package:catch_host_app/live/assistance/event_assistance_sweep_section.dart';
import 'package:catch_host_app/live/assistance/event_group_duty_board_section.dart';
import 'package:catch_host_app/live/assistance/event_success_room_setup_section.dart';
import 'package:catch_host_app/live/formats/formats_courts_controller.dart';
import 'package:catch_host_app/live/formats/formats_courts_setup_state.dart';
import 'package:catch_host_app/live/formats/formats_courts_state.dart';
import 'package:catch_host_app/live/formats/formats_crawl_controller.dart';
import 'package:catch_host_app/live/formats/formats_crawl_state.dart';
import 'package:catch_host_app/live/formats/formats_mix_controller.dart';
import 'package:catch_host_app/live/formats/formats_mix_state.dart';
import 'package:catch_host_app/live/formats/formats_pods_controller.dart';
import 'package:catch_host_app/live/formats/formats_pods_state.dart';
import 'package:catch_host_app/live/formats/formats_rules_controller.dart';
import 'package:catch_host_app/live/formats/formats_rules_state.dart';
import 'package:catch_host_app/live/formats/formats_run_controller.dart';
import 'package:catch_host_app/live/formats/formats_run_state.dart';
import 'package:catch_host_app/live/formats/formats_sweep_controller.dart';
import 'package:catch_host_app/live/formats/formats_sweep_state.dart';
import 'package:catch_host_app/live/formats/widgets/formats_typed_answers_section.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_room_map_controller.dart';
import 'package:catch_host_app/live/live_scores_state.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_live/domain/event_assistance_case_scope.dart';
import 'package:catch_live/domain/event_assistance_delivery_scope.dart';
import 'package:catch_live/domain/event_rehearsal.dart';
import 'package:catch_live/domain/event_success_layout.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/catch_async_state.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/event_success/event_group_duty_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_tokens/src/semantic/catch_theme_mode.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:riverpod/misc.dart' show Override;

import '../../live/matches_fixtures.dart';
import '../../support/live/formats_captures.dart';
import '../../support/live/formats_fixtures.dart';
import '../../support/live/live_captures.dart';
import '../../support/live/live_fixtures.dart';
import '../shared/host_live_capture.dart';

final _failure = StateError('The read was refused');

final _deliveries = EventAssistanceDeliveryQuery(
  organizerId: liveEvent.organizerId,
  eventId: liveEvent.id,
);

/// A running night with nothing placed, scored or waiting.
HostLiveState _live({
  bool needsChecking = false,
  bool scoresChecking = false,
  bool teamsChecking = false,
  Object? needsError,
  Object? scoresError,
  Object? teamsError,
}) => HostLiveState(
  status: HostLiveStatus.running,
  steps: livePlanSteps(1),
  activeIndex: 1,
  checkedIn: 14,
  booked: 16,
  places: 16,
  outcome: EventSuccessUnitOutcome.score,
  needsChecking: needsChecking,
  scoresChecking: scoresChecking,
  teamsChecking: teamsChecking,
  needsError: needsError,
  scoresError: scoresError,
  teamsError: teamsError,
);

List<Object> _with(List<Override> overrides) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...overrides,
];

AppRoleCapture _host(Widget child) =>
    AppRoleCapture(role: AppRole.host, child: child);

CatchRoot _parts(List<Widget> parts) => CatchRoot(
  theme: CatchThemeMode.night,
  child: CatchScreen(
    body: CatchPageBody.screen(
      child: CatchStack(gap: CatchStackGap.section, children: parts),
    ),
  ),
);

CatchRoot _sheet(Widget child) => CatchRoot(
  theme: CatchThemeMode.night,
  child: CatchScreen(
    body: const SizedBox.shrink(),
    overlay: CatchSheet.standard(title: 'Tonight', child: child),
  ),
);

/// A room with a saved layout and nobody placed in it.
const _emptyRoom = HostLiveRoomMap(
  layout: EventSuccessLayout(
    layoutId: 'four-tables',
    label: 'Four tables',
    units: [],
  ),
  assignments: [],
  revision: 1,
);

/// A practice with no made-up guests in it.
final _emptyPractice = EventRehearsalBootstrap(
  session: EventRehearsalSession(
    id: 'empty-practice',
    organizerId: 'organizer-1',
    sourceEventId: 'event-1',
    scenario: EventRehearsalScenario.lateAndNoShow,
    seed: 42,
    actorCount: 0,
    actionCount: 0,
    status: EventRehearsalStatus.running,
    setup: const EventRehearsalSetup(
      title: 'Tuesday Trivia Night',
      locationName: 'Courtyard Room',
      durationMinutes: 120,
      hostGoal: '',
      attendeePrompt: '',
      modules: [EventRehearsalModule.arrival],
    ),
    setupRevision: 1,
    runtimeRevision: 1,
    activeStepIndex: 0,
    virtualNow: hostLiveCaptureNow,
    fault: EventRehearsalFault.none,
    expiresAt: hostLiveCaptureNow.add(const Duration(hours: 20)),
  ),
  actors: const [],
  actions: const [],
  guestUrl: 'https://example.com/practice',
  canUseInternalFaults: false,
);

HostLiveScreen _roomScreen() => HostLiveScreen(
  organizer: HostOperationsFixtures.primaryOrganizer,
  event: liveEvent,
  onBack: () {},
  onOpenGuests: () {},
  initialView: HostLiveView.room,
  now: hostLiveCaptureNow,
);

final liveStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_live_no_plan',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveState(status: HostLiveStatus.noPlan)),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveState.loading()),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(
        HostLiveState(status: HostLiveStatus.error, error: _failure),
      ),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_now_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(_live()),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_now_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(
        _live(needsChecking: true, scoresChecking: true, teamsChecking: true),
      ),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_now_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(
        _live(
          needsError: _failure,
          scoresError: _failure,
          teamsError: _failure,
        ),
      ),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_tablet_parts_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(_live()),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_tablet_parts_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(
        _live(needsChecking: true, scoresChecking: true, teamsChecking: true),
      ),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_tablet_parts_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(
        _live(
          needsError: _failure,
          scoresError: _failure,
          teamsError: _failure,
        ),
      ),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNowCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_needs_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(_live()),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNeedsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_needs_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(
        liveEvent,
      ).overrideWithValue(_live(needsChecking: true)),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNeedsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_needs_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(
        liveEvent,
      ).overrideWithValue(_live(needsError: _failure)),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveNeedsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_room_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(_live()),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
      hostLiveRoomMapProvider(
        liveEvent,
      ).overrideWithValue(const CatchAsyncState.data(_emptyRoom)),
    ]),
    builder: (context) => _host(_roomScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_room_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(
        liveEvent,
      ).overrideWithValue(_live(teamsChecking: true)),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
      hostLiveRoomMapProvider(
        liveEvent,
      ).overrideWithValue(const CatchAsyncState.loading()),
    ]),
    builder: (context) => _host(_roomScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_room_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLiveTablet,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(
        liveEvent,
      ).overrideWithValue(_live(teamsError: _failure)),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
      hostLiveRoomMapProvider(
        liveEvent,
      ).overrideWithValue(CatchAsyncState.error(_failure)),
    ]),
    builder: (context) => _host(_roomScreen()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_results_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(_live()),
      hostLiveScoresControllerProvider(liveEvent).overrideWithValue(
        const HostLiveScoresState(status: HostLiveScoresStatus.ready),
      ),
    ]),
    builder: (context) => _host(hostLiveScoresCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_results_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(_live()),
      hostLiveScoresControllerProvider(
        liveEvent,
      ).overrideWithValue(const HostLiveScoresState.loading()),
    ]),
    builder: (context) => _host(hostLiveScoresCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_results_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostLiveControllerProvider(liveEvent).overrideWithValue(_live()),
      hostLiveScoresControllerProvider(liveEvent).overrideWithValue(
        HostLiveScoresState(
          status: HostLiveScoresStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostLiveScoresCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsCourtsState(
          status: HostFormatsCourtsStatus.noRotations,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_no_plan',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsCourtsState(status: HostFormatsCourtsStatus.noPlan),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsCourtsState(status: HostFormatsCourtsStatus.loading),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsControllerProvider(courtsEvent).overrideWithValue(
        HostFormatsCourtsState(
          status: HostFormatsCourtsStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_setup_no_plan',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsSetupControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsCourtsSetupState(
          status: HostFormatsCourtsSetupStatus.noPlan,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsSetupCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_setup_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsSetupControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsCourtsSetupState(
          status: HostFormatsCourtsSetupStatus.loading,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsSetupCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_setup_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsSetupControllerProvider(courtsEvent).overrideWithValue(
        HostFormatsCourtsSetupState(
          status: HostFormatsCourtsSetupStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsSetupCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_crawl_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCrawlControllerProvider(
        HostOperationsFixtures.primaryOrganizer,
        crawlEvent,
      ).overrideWithValue(
        const HostFormatsCrawlState(status: HostFormatsCrawlStatus.noRoute),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_crawl_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCrawlControllerProvider(
        HostOperationsFixtures.primaryOrganizer,
        crawlEvent,
      ).overrideWithValue(
        const HostFormatsCrawlState(status: HostFormatsCrawlStatus.loading),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_crawl_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCrawlControllerProvider(
        HostOperationsFixtures.primaryOrganizer,
        crawlEvent,
      ).overrideWithValue(
        HostFormatsCrawlState(
          status: HostFormatsCrawlStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_crawl_everyone_here',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCrawlControllerProvider(
        HostOperationsFixtures.primaryOrganizer,
        crawlEvent,
      ).overrideWithValue(
        hostFormatsCrawlState(
          event: crawlEvent,
          host: HostOperationsFixtures.primaryOrganizer.name,
          attendees: [
            for (final guest in crawlAttendees())
              if (guest.isCheckedIn) guest,
          ],
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_live_duty_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        EventGroupDutyBoardSection(
          group: groupDuties(
            groups: [groupDutyWire(guests: const {})],
          ).groups.single,
          eventEndsAt: hostLiveCaptureNow.add(const Duration(hours: 2)),
        ),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_event_rehearsal_late_guests_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        HostRehearsalLateJoinSection(rehearsal: _emptyPractice, onOpen: (_) {}),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_mix_no_plan',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsMixControllerProvider(mixEvent).overrideWithValue(
        const HostFormatsMixState(status: HostFormatsMixStatus.noPlan),
      ),
    ]),
    builder: (context) => _host(hostFormatsMixCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_mix_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsMixControllerProvider(mixEvent).overrideWithValue(
        const HostFormatsMixState(status: HostFormatsMixStatus.loading),
      ),
    ]),
    builder: (context) => _host(hostFormatsMixCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_mix_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsMixControllerProvider(mixEvent).overrideWithValue(
        HostFormatsMixState(
          status: HostFormatsMixStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsMixCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_pods_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsPodsControllerProvider(podsEvent).overrideWithValue(
        const HostFormatsPodsState(status: HostFormatsPodsStatus.noPods),
      ),
    ]),
    builder: (context) => _host(hostFormatsPodsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_pods_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsPodsControllerProvider(podsEvent).overrideWithValue(
        const HostFormatsPodsState(status: HostFormatsPodsStatus.loading),
      ),
    ]),
    builder: (context) => _host(hostFormatsPodsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_pods_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsPodsControllerProvider(podsEvent).overrideWithValue(
        HostFormatsPodsState(
          status: HostFormatsPodsStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsPodsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_run_no_plan',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRunControllerProvider(runEvent).overrideWithValue(
        const HostFormatsRunState(status: HostFormatsRunStatus.noPlan),
      ),
    ]),
    builder: (context) => _host(hostFormatsRunCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_run_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRunControllerProvider(runEvent).overrideWithValue(
        const HostFormatsRunState(status: HostFormatsRunStatus.loading),
      ),
    ]),
    builder: (context) => _host(hostFormatsRunCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_run_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRunControllerProvider(runEvent).overrideWithValue(
        HostFormatsRunState(
          status: HostFormatsRunStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsRunCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_sweep_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsSweepControllerProvider(crawlEvent).overrideWithValue(
        const HostFormatsSweepState(status: HostFormatsSweepStatus.loading),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlSweepCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_sweep_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsSweepControllerProvider(crawlEvent).overrideWithValue(
        HostFormatsSweepState(
          status: HostFormatsSweepStatus.error,
          kind: HostFormatsSweepKind.crawl,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlSweepCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_rules_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRulesControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsRulesState(status: HostFormatsRulesStatus.loading),
      ),
    ]),
    builder: (context) => _host(hostFormatsRulesCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_rules_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRulesControllerProvider(courtsEvent).overrideWithValue(
        HostFormatsRulesState(
          status: HostFormatsRulesStatus.error,
          error: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsRulesCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_courts_everyone_plays',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsCourtsControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsCourtsState(
          status: HostFormatsCourtsStatus.running,
          roundIndex: 0,
          rounds: 4,
          players: 4,
          courts: [
            HostFormatsCourt(
              index: 0,
              players: ['Asha', 'Bela', 'Chirag', 'Dev'],
            ),
          ],
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCourtsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_mix_no_tables',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsMixControllerProvider(mixEvent).overrideWithValue(
        HostFormatsMixState(
          status: HostFormatsMixStatus.running,
          plan: mixPlan(),
          steps: 4,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsMixCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_pods_no_runners',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsPodsControllerProvider(podsEvent).overrideWithValue(
        const HostFormatsPodsState(
          status: HostFormatsPodsStatus.ready,
          pods: [HostFormatsPod(id: 'chatty', label: 'Chatty', runners: [])],
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsPodsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_pods_checking',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsPodsControllerProvider(podsEvent).overrideWithValue(
        const HostFormatsPodsState(
          status: HostFormatsPodsStatus.ready,
          runners: 11,
          checking: true,
          pods: [HostFormatsPod(id: 'chatty', label: 'Chatty', runners: [])],
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsPodsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_pods_unread',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsPodsControllerProvider(podsEvent).overrideWithValue(
        HostFormatsPodsState(
          status: HostFormatsPodsStatus.ready,
          runners: 11,
          podsError: _failure,
          pods: const [
            HostFormatsPod(id: 'chatty', label: 'Chatty', runners: []),
          ],
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsPodsCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_run_everyone_back',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRunControllerProvider(runEvent).overrideWithValue(
        const HostFormatsRunState(
          status: HostFormatsRunStatus.running,
          stepTitle: 'Back to the jetty',
          stepIndex: 1,
          stepCount: 2,
          pods: [
            HostFormatsRunPod(
              id: 'chatty',
              label: 'Chatty',
              back: 11,
              total: 11,
            ),
          ],
          sweep: HostFormatsSweepState(
            status: HostFormatsSweepStatus.ready,
            checkedIn: 11,
          ),
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsRunCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_run_unread',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRunControllerProvider(runEvent).overrideWithValue(
        HostFormatsRunState(
          status: HostFormatsRunStatus.running,
          podsError: _failure,
          stepTitle: 'Back to the jetty',
          stepIndex: 1,
          stepCount: 2,
          sweep: const HostFormatsSweepState(
            status: HostFormatsSweepStatus.ready,
            checkedIn: 11,
          ),
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsRunCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_sweep_everyone_back',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsSweepControllerProvider(crawlEvent).overrideWithValue(
        const HostFormatsSweepState(
          status: HostFormatsSweepStatus.ready,
          kind: HostFormatsSweepKind.crawl,
          checkedIn: 8,
          closeOutChecking: true,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlSweepCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_sweep_then_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsSweepControllerProvider(crawlEvent).overrideWithValue(
        HostFormatsSweepState(
          status: HostFormatsSweepStatus.ready,
          kind: HostFormatsSweepKind.crawl,
          checkedIn: 8,
          closeOutError: _failure,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsCrawlSweepCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_rules_no_answers',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRulesControllerProvider(courtsEvent).overrideWithValue(
        HostFormatsRulesState(
          status: HostFormatsRulesStatus.ready,
          sources: hostFormatsRulesState(rulesPreview()).sources,
          rosterCount: 12,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsRulesCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_rules_no_questions',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      hostFormatsRulesControllerProvider(courtsEvent).overrideWithValue(
        const HostFormatsRulesState(
          status: HostFormatsRulesStatus.ready,
          rosterCount: 12,
        ),
      ),
    ]),
    builder: (context) => _host(hostFormatsRulesCapture()),
  ),
  ScreenCaptureEntry(
    id: 'host_formats_typed_answers_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        HostFormatsTypedAnswersSection(
          options: const [],
          groups: const [],
          unsortedGuestCount: 0,
          unsorted: const [],
          onChanged: (_) {},
        ),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_nobody',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(matchesEvent, matchesBefore(HostMatchesStatus.nobody)),
    ),
    builder: (context) => _host(contestsScreen(matchesEvent)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_no_courts',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(
        matchesEvent,
        matchesBefore(HostMatchesStatus.noCourts),
      ),
    ),
    builder: (context) => _host(contestsScreen(matchesEvent)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_no_teams',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(matchesEvent, matchesBefore(HostMatchesStatus.noTeams)),
    ),
    builder: (context) => _host(contestsScreen(matchesEvent)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_ready',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(matchesEvent, matchesBefore(HostMatchesStatus.ready)),
    ),
    builder: (context) => _host(contestsScreen(matchesEvent)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(matchesEvent, matchesBefore(HostMatchesStatus.loading)),
    ),
    builder: (context) => _host(contestsScreen(matchesEvent)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(
        matchesEvent,
        HostMatchesState(status: HostMatchesStatus.error, error: _failure),
        live: contestsLiveState(needs: [HostLiveHelpNeed(liveHelpRequest())]),
      ),
    ),
    builder: (context) => _host(contestsScreen(matchesEvent)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_standings_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(matchesEvent, matchesBefore(HostMatchesStatus.ready)),
    ),
    builder: (context) =>
        _host(contestsScreen(matchesEvent, view: HostLiveView.scores)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_standings_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(matchesEvent, matchesBefore(HostMatchesStatus.loading)),
    ),
    builder: (context) =>
        _host(contestsScreen(matchesEvent, view: HostLiveView.scores)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_standings_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(
        matchesEvent,
        HostMatchesState(status: HostMatchesStatus.error, error: _failure),
      ),
    ),
    builder: (context) =>
        _host(contestsScreen(matchesEvent, view: HostLiveView.scores)),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_marks_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(
      contestsOverrides(turnsEvent, turnsBoardState(marks: const [])),
    ),
    builder: (context) =>
        _host(contestsScreen(turnsEvent, view: HostLiveView.scores)),
  ),
  ScreenCaptureEntry(
    id: 'host_live_groups_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        EventAssistanceGroupRosterSection(guests: const [], onReview: (_) {}),
        EventAssistanceBreaksSection(
          event: liveEvent,
          attendees: const AsyncValue.data(<EventAttendee>[]),
        ),
        const EventAssistanceSweepSection(guests: [], onReview: null),
        EventSuccessRoomSetupSection(
          layoutsState: const CatchAsyncState.data(<EventSuccessLayout>[]),
          selectedLayoutId: null,
          usesWholeGroup: false,
          enabled: true,
          isSavingLayout: false,
          onSelected: (_) {},
          onSaveLayout: (layout) async => layout,
        ),
        EventSuccessGroupOverrideRoundSection(
          round: GroupOverrideRoundDraft(roundIndex: 0, groups: []),
          participantUids: const [],
          participantLabel: (id) => id,
          onChanged: () {},
          onAddGroup: () {},
          onAddMember: (_) {},
          onRemoveGroup: (_) {},
          onRemoveMember: (_, _) {},
        ),
        EventSuccessRotationOverrideRoundSection(
          round: RotationOverrideRoundDraft(roundIndex: 0, pairings: []),
          participantUids: const [],
          participantLabel: (id) => id,
          onChanged: () {},
          onAddPair: () {},
          onRemovePair: (_) {},
        ),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_groups_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        EventAssistanceGroupRosterSection(
          guests: const [],
          onReview: (_) {},
          loading: true,
        ),
        EventAssistanceBreaksSection(
          event: liveEvent,
          attendees: const AsyncValue<List<EventAttendee>>.loading(),
        ),
        EventSuccessRoomSetupSection(
          layoutsState: const CatchAsyncState.loading(),
          selectedLayoutId: null,
          usesWholeGroup: false,
          enabled: true,
          isSavingLayout: false,
          onSelected: (_) {},
          onSaveLayout: (layout) async => layout,
        ),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_groups_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        EventAssistanceGroupRosterSection(
          guests: const [],
          onReview: (_) {},
          error: _failure,
          onReload: () {},
        ),
        EventAssistanceBreaksSection(
          event: liveEvent,
          attendees: AsyncValue<List<EventAttendee>>.error(
            _failure,
            StackTrace.empty,
          ),
        ),
        EventSuccessRoomSetupSection(
          layoutsState: CatchAsyncState.error(_failure),
          selectedLayoutId: null,
          usesWholeGroup: false,
          enabled: true,
          isSavingLayout: false,
          onSelected: (_) {},
          onSaveLayout: (layout) async => layout,
        ),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_help_open_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _sheet(
        EventAssistanceHelpQueueSection(
          items: const [],
          status: AssistanceCaseStatus.open,
          onStatus: (_) {},
          onReview: (_) {},
          onReload: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_help_handled_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _sheet(
        EventAssistanceHelpQueueSection(
          items: const [],
          status: AssistanceCaseStatus.resolved,
          onStatus: (_) {},
          onReview: (_) {},
          onReload: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_help_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _sheet(
        EventAssistanceHelpQueueSection(
          items: const [],
          status: AssistanceCaseStatus.open,
          onStatus: (_) {},
          onReview: (_) {},
          onReload: () {},
          loading: true,
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_help_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _sheet(
        EventAssistanceHelpQueueSection(
          items: const [],
          status: AssistanceCaseStatus.open,
          onStatus: (_) {},
          onReview: (_) {},
          onReload: () {},
          error: _failure,
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_messages_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _sheet(
        EventAssistanceDeliveryQueueSection(
          items: const [],
          actorUid: 'host-1',
          onReview: (_) {},
          onReload: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_messages_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      eventAssistanceDeliveriesProvider(
        _deliveries,
      ).overrideWithBuild((ref, _) => const AsyncValue.loading()),
    ]),
    builder: (context) => _host(
      EventAssistanceDeliveryQueueSheet(
        organizerId: liveEvent.organizerId,
        eventId: liveEvent.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_messages_failed',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with([
      eventAssistanceDeliveriesProvider(_deliveries).overrideWithBuild(
        (ref, _) => AsyncValue.error(_failure, StackTrace.empty),
      ),
    ]),
    builder: (context) => _host(
      EventAssistanceDeliveryQueueSheet(
        organizerId: liveEvent.organizerId,
        eventId: liveEvent.id,
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_departures_empty',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _sheet(
        EventAssistanceDepartureHistorySection(
          items: const [],
          contextMessage: 'Group A',
          onCheckpoint: (_) {},
          onReload: () {},
        ),
      ),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_departure_roster',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        EventAssistanceDepartureRosterSection(
          guests: const [],
          selectedIds: const {},
          onChanged: (_) {},
        ),
      ]),
    ),
  ),
  ScreenCaptureEntry(
    id: 'host_live_roster_search_no_match',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: hostLivePhone,
    disableAnimations: true,
    providerOverrides: _with(const []),
    builder: (context) => _host(
      _parts([
        EventAssistanceDepartureRosterSection(
          guests: const [
            (id: 'guest-1', name: 'Tara Menon'),
            (id: 'guest-2', name: 'Rohan Iyer'),
          ],
          selectedIds: const {},
          onChanged: (_) {},
        ),
      ]),
    ),
    drive: (tester) => tester.enterText(find.byType(EditableText), 'Zoya'),
  ),
];

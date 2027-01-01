import 'package:catch_events/domain/event.dart';
import 'package:catch_formats/formats.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_controller.dart';
import 'package:catch_host_app/live/live_night_alerts_controller.dart';
import 'package:catch_host_app/live/live_night_alerts_state.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/matches/matches_controller.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_kernel/activity_taxonomy.dart';
import 'package:catch_live/domain/event_contest_board.dart';
import 'package:catch_live/domain/event_contest_unsent.dart';
import 'package:catch_live/domain/event_success_plan.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_test_support/events_test_helpers.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod/misc.dart' show Override;

import '../support/events/events_fixtures.dart';
import '../support/live/live_fixtures.dart';

/// Two events on the live board: a doubles tournament and a demo day, both at
/// 10:41 AM.

final matchesEvent = buildEvent(
  organizerId: 'org-1',
  name: 'Summer Doubles',
  startTime: contestFixtureStart,
  endTime: contestFixtureAt(180),
  eventFormat: EventFormatSnapshot.fromActivityKind(ActivityKind.pickleball),
);

final turnsEvent = matchesEvent.copyWith(name: 'Demo Day');

EventSuccessPlan contestsPlan(
  EventProgression progression, {
  Event? event,
  int courts = 3,
}) =>
    EventSuccessPlan.defaultForEvent(
      event ?? matchesEvent,
      now: contestFixtureStart,
    ).copyWith(
      status: EventSuccessPlanStatus.live,
      progression: progression,
      entry: const EventEntrySettings.person(),
      structureConfig: EventSuccessStructureConfig(
        unitKind: EventSuccessUnitKind.pairs,
        unitSize: 2,
        resourceCapacity: courts == 0
            ? null
            : EventSuccessResourceCapacity(
                concurrentUnits: courts,
                resourceLabelId: EventSuccessResourceLabelId.court,
                seatsPerUnit: null,
              ),
      ),
    );

const matchesProgression = EventProgression(
  kind: EventProgressionKind.poolsThenKnockout,
  thirdPlace: true,
);
const turnsProgression = EventProgression(kind: EventProgressionKind.turns);

const turnMarks = [
  EventContestMark(entryId: 'lantern', scorerUid: 'judge-1', mark: 7),
  EventContestMark(
    entryId: 'lantern',
    scorerUid: 'judge-2',
    mark: 8,
    note: 'Clear demo.',
  ),
  EventContestMark(entryId: 'kettle', scorerUid: 'judge-1', mark: 8.5),
];

HostMatchesState matchesBoardState({
  EventContestBoard? board,
  List<EventContestUnsent> sends = const [],
}) => hostMatchesState(
  plan: contestsPlan(matchesProgression),
  board: board ?? matchBoard(),
  sends: sends,
  people: const {
    'otters': ['a-1', 'a-2'],
    'biscuits': ['a-3', 'a-4'],
  },
);

HostMatchesState turnsBoardState({
  EventContestBoard? board,
  List<EventContestMark> marks = turnMarks,
}) => hostMatchesState(
  plan: contestsPlan(turnsProgression, event: turnsEvent),
  board: board ?? turnBoard(),
  marks: marks,
);

/// Before a draw, once [status] is what stands in the way.
HostMatchesState matchesBefore(
  HostMatchesStatus status, {
  EventProgression progression = matchesProgression,
}) => HostMatchesState(status: status, plan: contestsPlan(progression));

HostLiveState contestsLiveState({
  HostLiveStatus status = HostLiveStatus.running,
  List<HostLiveNeed> needs = const [],
}) => HostLiveState(
  status: status,
  steps: livePlanSteps(1),
  activeIndex: 1,
  liveControlRevision: 3,
  checkedIn: 14,
  booked: 16,
  places: 16,
  needs: needs,
  contests: true,
);

List<Override> contestsOverrides(
  Event event,
  HostMatchesState matches, {
  HostLiveState? live,
}) => [
  hostLiveControllerProvider(
    event,
  ).overrideWithValue(live ?? contestsLiveState()),
  hostMatchesControllerProvider(event).overrideWithValue(matches),
];

Widget contestsScreen(Event event, {HostLiveView view = HostLiveView.now}) =>
    HostLiveScreen(
      organizer: HostOperationsFixtures.primaryOrganizer,
      event: event,
      onBack: () {},
      onOpenGuests: () {},
      initialView: view,
      now: contestFixtureNow,
    );

final checkedInGuest = eventsAttendee('a-1', 'Asha Rao');

/// The board of matches or turns as the live page shows it, and its table.
final matchesCaptures = <ScreenCaptureEntry>[
  for (final (id, event, state, view) in [
    ('host_matches_board', matchesEvent, matchesBoardState(), HostLiveView.now),
    (
      'host_matches_standings',
      matchesEvent,
      matchesBoardState(),
      HostLiveView.scores,
    ),
    ('host_matches_turns', turnsEvent, turnsBoardState(), HostLiveView.now),
    (
      'host_matches_turns_marks',
      turnsEvent,
      turnsBoardState(),
      HostLiveView.scores,
    ),
    (
      'host_matches_no_courts',
      matchesEvent,
      matchesBefore(HostMatchesStatus.noCourts),
      HostLiveView.now,
    ),
    (
      'host_matches_loading',
      matchesEvent,
      const HostMatchesState.loading(),
      HostLiveView.now,
    ),
    (
      'host_matches_error',
      matchesEvent,
      matchesBefore(HostMatchesStatus.error),
      HostLiveView.now,
    ),
  ])
    ScreenCaptureEntry(
      id: id,
      routeIds: const <String>['hostAppEventManageScreen'],
      device: CaptureDevice.claudePhone390,
      disableAnimations: true,
      providerOverrides: [
        ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
        ...contestsOverrides(event, state),
        hostLiveNightAlertsProvider(
          event,
          hostLiveAlertMinute(contestFixtureNow),
        ).overrideWithValue(const HostLiveNightAlerts()),
      ],
      builder: (context) => AppRoleCapture(
        role: AppRole.host,
        child: contestsScreen(event, view: view),
      ),
    ),
];

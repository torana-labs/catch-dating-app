// The board of matches or turns as an event's live page shows it, and its
// table.

import 'package:catch_events/domain/event.dart';
import 'package:catch_host_app/live/live_body.dart';
import 'package:catch_host_app/live/live_night_alerts_controller.dart';
import 'package:catch_host_app/live/live_night_alerts_state.dart';
import 'package:catch_host_app/live/live_screen.dart';
import 'package:catch_host_app/live/live_state.dart';
import 'package:catch_host_app/live/matches/matches_state.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/event_success/event_contest_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/app_role_capture.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:riverpod/misc.dart' show Override;

import '../../live/matches_fixtures.dart';

List<Override> _overrides(Event event, HostMatchesState state) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...contestsOverrides(event, state),
  hostLiveNightAlertsProvider(
    event,
    hostLiveAlertMinute(contestFixtureNow),
  ).overrideWithValue(const HostLiveNightAlerts()),
];

Widget _live(Event event, {HostLiveView view = HostLiveView.now}) =>
    AppRoleCapture(
      role: AppRole.host,
      child: contestsScreen(event, view: view),
    );

final matchesCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_matches_board',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(matchesEvent, matchesBoardState()),
    builder: (context) => _live(matchesEvent),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_standings',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(matchesEvent, matchesBoardState()),
    builder: (context) => _live(matchesEvent, view: HostLiveView.scores),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_turns',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(turnsEvent, turnsBoardState()),
    builder: (context) => _live(turnsEvent),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_turns_marks',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(turnsEvent, turnsBoardState()),
    builder: (context) => _live(turnsEvent, view: HostLiveView.scores),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_no_courts',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(
      matchesEvent,
      matchesBefore(HostMatchesStatus.noCourts),
    ),
    builder: (context) => _live(matchesEvent),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_loading',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(
      matchesEvent,
      const HostMatchesState.loading(),
    ),
    builder: (context) => _live(matchesEvent),
  ),
  ScreenCaptureEntry(
    id: 'host_matches_error',
    routeIds: const <String>['hostAppEventManageScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _overrides(
      matchesEvent,
      matchesBefore(HostMatchesStatus.error),
    ),
    builder: (context) => _live(matchesEvent),
  ),
];

// Empty, loading and failed states of Today: each entry draws the route's own
// screen with one read still waiting, refused, or answered with nothing.

import 'package:catch_bookings/data/host_requests_repository.dart';
import 'package:catch_bookings/domain/host_request.dart';
import 'package:catch_host_app/today/host_today_controller.dart';
import 'package:catch_host_app/today/host_today_requests_sheet.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shared/host_routed_shell_capture.dart';

final _organizer = HostOperationsFixtures.primaryOrganizer;
final _now = DateTime(2026, 10, 27, 16);
final _failure = StateError('The read was refused');

List<Object> _today(HostTodayState state) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  ...hostOperationsProviderOverrides(
    hostedOrganizers: [_organizer],
    ownedOrganizers: [_organizer],
  ),
  hostTodayControllerProvider(
    HostTodayRequest(
      organizerId: _organizer.id,
      accountId: HostOperationsFixtures.hostUid,
      now: _now,
      cityName: _organizer.location,
    ),
  ).overrideWithValue(state),
];

HostRoutedShellCapture _todayScreen() => HostRoutedShellCapture(
  initialLocation: '/host/today',
  activeIndex: 0,
  child: HostTodayScreen(initialOrganizerId: _organizer.id, now: _now),
);

List<Object> _requests(AsyncValue<HostRequests> requests) => [
  ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
  hostOrganizerRequestsProvider(_organizer.id).overrideWithValue(requests),
];

final todayStateCaptures = <ScreenCaptureEntry>[
  ScreenCaptureEntry(
    id: 'host_today_parts_loading',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _today(
      const HostTodayState(
        status: HostTodayStatus.empty,
        needsYou: HostTodayNeedsYou(checking: true),
        statsPending: true,
      ),
    ),
    builder: (context) => _todayScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_today_parts_failed',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _today(
      const HostTodayState(
        status: HostTodayStatus.empty,
        needsYou: HostTodayNeedsYou(failed: true),
        statsFailed: true,
      ),
    ),
    builder: (context) => _todayScreen(),
  ),
  ScreenCaptureEntry(
    id: 'host_requests_loading',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _requests(const AsyncValue.loading()),
    builder: (context) => HostTodayRequestsSheet(organizerId: _organizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_requests_failed',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _requests(AsyncValue.error(_failure, StackTrace.empty)),
    builder: (context) => HostTodayRequestsSheet(organizerId: _organizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_requests_empty',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _requests(
      const AsyncValue.data(HostRequests(rows: [], complete: true)),
    ),
    builder: (context) => HostTodayRequestsSheet(organizerId: _organizer.id),
  ),
  ScreenCaptureEntry(
    id: 'host_requests_filter_empty',
    routeIds: const <String>['hostTodayScreen'],
    device: CaptureDevice.claudePhone390,
    disableAnimations: true,
    providerOverrides: _requests(
      AsyncValue.data(
        HostRequests(
          rows: [
            todayRequest('guest-1', HostRequestKind.request, name: 'Rohan'),
            todayRequest('guest-2', HostRequestKind.request, name: 'Meera'),
          ],
          complete: true,
        ),
      ),
    ),
    builder: (context) => HostTodayRequestsSheet(organizerId: _organizer.id),
    drive: (tester) => tester.tap(
      find.byKey(const ValueKey<String>('host-requests-filter-waitlist')),
    ),
  ),
];

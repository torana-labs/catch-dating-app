// Marketing capture `host_insights_phone`. One file per marketing capture keeps each
// capture's inputs to its own imports; see docs/marketing_app_media_pipeline.md.

import 'package:catch_host_app/insights/host_insights_screen.dart';
import 'package:catch_organizers/data/organizers_repository.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/screen_capture_entry.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';

import '../shared/door_capture.dart';
import '../shared/host_insights_capture.dart';
import '../shared/host_routed_shell_capture.dart';

// Thirty days of the organiser's page in Catch Host: bookings each week, the
// best nights, and where visitors came from.
final hostInsightsPhoneCapture = ScreenCaptureEntry(
  id: 'host_insights_phone',
  routeIds: const <String>['hostOrganizersScreen'],
  device: CaptureDevice.claudePhone390,
  marketingFixtureKeys: const <String>['hostOrganizer.insights'],
  providerOverrides: [
    ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
    ...hostOperationsProviderOverrides(
      hostedOrganizers: [hostTodayOrganizer],
      ownedOrganizers: [hostTodayOrganizer],
      analyticsRepository: HostFixtureAnalyticsRepository(
        report: hostInsightsReport(),
      ),
    ),
    watchOrganizerProvider(
      hostTodayOrganizer.id,
    ).overrideWith((ref) => Stream.value(hostTodayOrganizer)),
  ],
  builder: (context) => HostRoutedShellCapture(
    initialLocation: '/host/organizer',
    activeIndex: 4,
    child: HostInsightsScreen(initialOrganizerId: hostTodayOrganizer.id),
  ),
);

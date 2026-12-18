import 'package:catch_host_app/organizer/selection/host_organizer_switcher_sheet.dart';
import 'package:catch_host_app/today/host_today_screen.dart';
import 'package:catch_platform/device/connectivity_service.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_annotation/widgetbook_annotation.dart' as widgetbook;

import '../../support/page_preview.dart';
import 'preview.dart';
import 'shell_fixture.dart';

final _longNameOwnerOrganizer = HostOperationsFixtures.primaryOrganizer
    .copyWith(
      id: 'design-host-long-owner-club',
      name: 'Bandra Sea Face Morning Run Club for New Members',
      area: 'Bandra West Promenade',
    );

final _longNameCoHostedOrganizer = HostOperationsFixtures.coHostedOrganizer
    .copyWith(
      id: 'design-host-long-cohost-club',
      name: 'South Mumbai Rooftop Dinner Collective With Guest Hosts',
      area: 'Fort and Kala Ghoda',
    );

final _longNameEvent = HostOperationsFixtures.upcomingEvent.copyWith(
  id: 'design-host-long-name-event',
  organizerId: _longNameOwnerOrganizer.id,
  meetingPoint: 'Bandra West Promenade amphitheatre',
  meetingLocation: HostOperationsFixtures.upcomingEvent.meetingLocation!
      .copyWith(name: 'Bandra West Promenade amphitheatre'),
);

// Every state renders on one fixed morning, so the date, the greeting and
// which events count as this week stay the same from run to run. The fixture
// events start that evening and later in the week. The shell's reads start
// settled at that moment, so a golden captures them.
final _todayNow = DateTime(2030, 6, 24, 10);

@widgetbook.UseCase(
  name: 'Covered by host home route states',
  type: CatchEmptyState,
  path: '[P1 product surfaces]/Host operations/Composed sections',
)
Widget hostHomeRouteStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'HostTodayScreen',
    contractId: 'screen.host.home',
    children: [
      WidgetbookPageStateCard(
        label: 'auth required',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            uid: null,
            child: HostTodayScreen(now: _todayNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'clubs loading',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            hostedOrganizersValue: const AsyncLoading(),
            child: HostTodayScreen(now: _todayNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'clubs error',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            hostedOrganizersValue: AsyncError(
              StateError('Hosted clubs failed'),
              StackTrace.empty,
            ),
            child: HostTodayScreen(now: _todayNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'clubs offline',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            hostedOrganizersValue: AsyncError(
              obviousOfflineException(),
              StackTrace.empty,
            ),
            child: HostTodayScreen(now: _todayNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'events offline',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            organizerEventValues: {
              HostOperationsFixtures.dinnerOrganizer.id: AsyncError(
                obviousOfflineException(),
                StackTrace.empty,
              ),
            },
            child: HostTodayScreen(
              now: _todayNow,
              initialOrganizerId: HostOperationsFixtures.dinnerOrganizer.id,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'empty host account',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            hostedOrganizers: [],
            ownedOrganizers: [],
            child: HostTodayScreen(now: _todayNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'populated host dashboard',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            child: HostTodayScreen(now: _todayNow),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'owner and co-host switcher',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            hostedOrganizers: HostOperationsFixtures.organizers,
            ownedOrganizers: [
              HostOperationsFixtures.primaryOrganizer,
              HostOperationsFixtures.dinnerOrganizer,
            ],
            child: HostTodayScreen(
              now: _todayNow,
              initialOrganizerId: 'design-host-cohost-club',
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'long club names',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            hostedOrganizers: [
              _longNameOwnerOrganizer,
              _longNameCoHostedOrganizer,
            ],
            ownedOrganizers: [_longNameOwnerOrganizer],
            organizerEventValues: {
              _longNameOwnerOrganizer.id: AsyncData([_longNameEvent]),
              _longNameCoHostedOrganizer.id: const AsyncData([]),
            },
            child: HostTodayScreen(
              now: _todayNow,
              initialOrganizerId: _longNameOwnerOrganizer.id,
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'co-host empty events',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            hostedOrganizers: [HostOperationsFixtures.coHostedOrganizer],
            ownedOrganizers: const [],
            child: HostTodayScreen(
              now: _todayNow,
              initialOrganizerId: 'design-host-cohost-club',
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'text scale 2.0',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookMediaOverride(
            textScaler: TextScaler.linear(2),
            child: WidgetbookHostShellScope(
              settledAt: _todayNow,
              child: HostTodayScreen(now: _todayNow),
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'reduced motion',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookMediaOverride(
            disableAnimations: true,
            child: WidgetbookHostShellScope(
              settledAt: _todayNow,
              child: HostTodayScreen(now: _todayNow),
            ),
          ),
        ),
      ),
      WidgetbookPageStateCard(
        label: 'dark theme',
        child: WidgetbookHostDeviceFrame(
          child: WidgetbookHostShellScope(
            settledAt: _todayNow,
            themeMode: ThemeMode.dark,
            child: HostTodayScreen(now: _todayNow),
          ),
        ),
      ),
    ],
  );
}

@widgetbook.UseCase(
  name: 'Long-press switcher states',
  type: HostOrganizerSwitcherSheet,
  path: '[P1 product surfaces]/Host operations/Composed sections',
)
Widget hostOrganizerSwitcherSheetStates(BuildContext context) {
  return WidgetbookPageCatalogFrame(
    title: 'HostOrganizerSwitcherSheet',
    contractId: 'component.host.navigation.organizer-switcher',
    children: [
      WidgetbookPageStateCard(
        label: 'long-press switcher sheet',
        child: WidgetbookHostHomeSectionFrame(
          child: HostOrganizerSwitcherSheet(
            uid: HostOperationsFixtures
                .primaryOrganizer
                .ownerOrPrimaryHostUserId!,
            organizers: HostOperationsFixtures.organizers,
            selectedOrganizerId: HostOperationsFixtures.primaryOrganizer.id,
          ),
        ),
      ),
    ],
  );
}

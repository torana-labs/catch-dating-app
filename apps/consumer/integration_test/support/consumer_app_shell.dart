/// The guest app's entry into the shared app-shell harness.
///
/// The harness boots whichever router it is given and names neither app, so
/// it can sit in catch_test_support below both. The guest suites boot the
/// guest router through [pumpCatchAppShell]; Host journeys pass the Host
/// router to `pumpAppShell` themselves.
library;

import 'package:catch_consumer_app/chats/event_chat_directory_controller.dart';
import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_dating_app/contexts/organizers/domain/organizer.dart';
import 'package:catch_dating_app/explore/presentation/explore_view_model.dart';
import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

export 'package:catch_test_support/app_shell/app_shell_test_harness.dart';

/// Pumps the guest app with the guest router.
///
/// Explore's own providers are faked here rather than in
/// `appShellTestOverrides`, which the Host journeys share: the feed boots
/// empty, and the club lists show the organizers the overrides were built
/// with.
Future<void> pumpCatchAppShell(
  WidgetTester tester, {
  String initialRoute = '/',
  required AppShellTestOverrides overrides,
}) => pumpAppShell(
  tester,
  initialRoute: initialRoute,
  overrides: [
    ...overrides,
    exploreFeedViewModelProvider.overrideWithValue(
      const AsyncData(ExploreFeedViewModel(items: [])),
    ),
    exploreOrganizersViewModelProvider.overrideWithValue(
      AsyncData(
        ExploreViewModel(
          joinedOrganizers: [
            for (final organizer in overrides.organizers)
              if (overrides.joinedOrganizerIds.contains(organizer.id))
                organizer,
          ],
          allOrganizers: overrides.organizers,
          joinedOrganizerIds: overrides.joinedOrganizerIds,
        ),
      ),
    ),
    exploreSourceOrganizersProvider.overrideWithValue(
      AsyncData<List<Organizer>>(overrides.organizers),
    ),
    filteredExploreOrganizersProvider.overrideWithValue(
      AsyncData<List<Organizer>>(overrides.organizers),
    ),
    eventChatDirectoryProvider.overrideWith((ref) => Stream.value(const [])),
  ],
  routerProvider: consumerGoRouterProvider,
);

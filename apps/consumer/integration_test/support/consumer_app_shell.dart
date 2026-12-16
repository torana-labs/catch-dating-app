/// The guest app's entry into the shared app-shell harness.
///
/// The harness boots whichever router it is given and names neither app, so
/// it can sit in catch_test_support below both. The guest suites boot the
/// guest router through [pumpCatchAppShell]; Host journeys pass the Host
/// router to `pumpAppShell` themselves.
library;

import 'package:catch_consumer_app/explore/explore_feed_providers.dart';
import 'package:catch_consumer_app/explore/explore_feed_view_model.dart';
import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_dating_app/chats/presentation/inbox/event_chat_directory_controller.dart';
import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

export 'package:catch_test_support/app_shell/app_shell_test_harness.dart';

/// Pumps the guest app with the guest router.
///
/// The guest Explore feed boots empty here rather than in
/// `appShellTestOverrides`, which the Host journeys share.
Future<void> pumpCatchAppShell(
  WidgetTester tester, {
  String initialRoute = '/',
  required List<Object> overrides,
}) => pumpAppShell(
  tester,
  initialRoute: initialRoute,
  overrides: [
    ...overrides,
    exploreFeedViewModelProvider.overrideWithValue(
      const AsyncData(ExploreFeedViewModel(items: [])),
    ),
    eventChatDirectoryProvider.overrideWith((ref) => Stream.value(const [])),
  ],
  routerProvider: consumerGoRouterProvider,
);

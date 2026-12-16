/// The guest app's entry into the shared app-shell harness.
///
/// The harness boots whichever router it is given and names neither app, so
/// it can sit in catch_test_support below both. The guest suites boot the
/// guest router through [pumpCatchAppShell]; Host journeys pass the Host
/// router to `pumpAppShell` themselves.
library;

import 'package:catch_consumer_app/routing/consumer_router.dart';
import 'package:catch_test_support/app_shell/app_shell_test_harness.dart';
import 'package:flutter_test/flutter_test.dart';

export 'package:catch_test_support/app_shell/app_shell_test_harness.dart';

/// Pumps the guest app with the guest router.
Future<void> pumpCatchAppShell(
  WidgetTester tester, {
  String initialRoute = '/',
  required List<Object> overrides,
}) => pumpAppShell(
  tester,
  initialRoute: initialRoute,
  overrides: overrides,
  routerProvider: consumerGoRouterProvider,
);

// Capture fixtures shared by more than one catalog entry. Only the entries
// that import this file depend on it.

import 'package:catch_test_support/ui_captures/fixtures/sales_demo_synthetic_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/capture_fixtures.dart';

final marketingHostReportEvent = hostMarketingIndiaScenario.event(
  captureFixtures,
  'hostPostEventReport',
);

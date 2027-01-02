import 'package:catch_test_support/ui_captures/support/capture_runner.dart';

import 'host_capture_catalog.dart';

// The pictures the public website shows must never show an app error.
void main() => testMarketingCapturesShowNoErrors(
  marketingScreenCaptures.keys,
  findScreenCapture,
);

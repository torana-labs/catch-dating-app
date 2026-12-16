import 'package:catch_test_support/ui_captures/support/capture_runner.dart';

import '../../apps/consumer/test/ui_captures/catalog/screen_capture_catalog.dart';

// Guest and shared-page captures. Host captures run through
// host/host_capture_runner_test.dart; tool/ui_capture/run_captures.mjs picks
// the runner whose catalog declares each id.
void main() => runScreenCaptures(findScreenCapture, defaultIds: 'profile_self');

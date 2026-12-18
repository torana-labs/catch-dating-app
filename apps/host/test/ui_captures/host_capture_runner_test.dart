import 'package:catch_test_support/ui_captures/support/capture_runner.dart';
import 'host_capture_catalog.dart';

// Host captures. tool/ui_capture/run_captures.mjs runs this for every id
// that host_capture_catalog.dart declares.
void main() =>
    runScreenCaptures(findScreenCapture, defaultIds: 'host_home_dashboard');

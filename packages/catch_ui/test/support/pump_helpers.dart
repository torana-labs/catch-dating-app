import 'package:flutter_test/flutter_test.dart';

// Catch UI tests stay inside the package (no_root_test_imports_test), so they
// keep their own copy of the deterministic pump helpers that
// package:catch_test_support/test_pump_helpers.dart gives the app suites.

const _frame = Duration(milliseconds: 16);
const _maximumFrames = 120;

/// Pumps one frame, then 16ms frames until nothing is scheduled, and fails
/// after 120 frames instead of waiting on an animation that never ends.
Future<void> pumpUi(WidgetTester tester) async {
  await tester.pump();
  for (var frame = 0; frame < _maximumFrames; frame += 1) {
    if (!tester.binding.hasScheduledFrame) return;
    await tester.pump(_frame);
  }
  throw TestFailure(
    'Catch UI still scheduled frames after $_maximumFrames test frames.',
  );
}

/// Advances a known animation or clock interval, such as a tooltip's wait.
Future<void> pumpUiFor(WidgetTester tester, Duration duration) =>
    tester.pump(duration);

import 'dart:io';

import 'package:catch_host_app/today/host_today_body.dart';
import 'package:catch_host_app/today/host_today_setup_controller.dart';
import 'package:catch_host_app/today/host_today_state.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/today/host_today_fixtures.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:catch_tokens/catch_tokens.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Today for an organizer with no events yet.
Widget _newHost(BuildContext context) => CatchRoot(
  register: CatchRegister.quiet,
  child: CatchScreen(
    body: HostTodayBody(
      state: const HostTodayState(status: HostTodayStatus.empty),
      now: todayNow,
      setupSteps: HostTodaySetupStep.values,
      onSetupStep: (_) {},
      onHideSetup: () {},
      onOpenEvent: (_) {},
      onOpenAttention: (_) {},
      onOpenRequests: (_) {},
      onOpenRefunds: () {},
      onOpenAgentApprovals: () {},
      onOpenApplications: () {},
      onAction: (_) {},
      onViewEvents: () {},
      onOpenInsights: () {},
      onRetry: () {},
    ),
  ),
);

/// Draws a new host's Today to PNGs when TODAY_CAPTURE_DIR is set; otherwise
/// it only proves it builds at each size.
void main() {
  const directory = String.fromEnvironment('TODAY_CAPTURE_DIR');
  const phone = CaptureDevice(id: 'today-phone', size: Size(390, 900));
  const large = CaptureDevice(id: 'today-large-text', size: Size(390, 2600));
  const wide = CaptureDevice(id: 'today-wide', size: Size(1440, 700));
  setUpAll(loadCatchTestFonts);
  for (final (id, device) in [
    ('host_today_setup_phone', phone),
    ('host_today_setup_large_text', large),
    ('host_today_setup_wide', wide),
  ]) {
    testWidgets('$id renders', (tester) async {
      final output = directory.isEmpty
          ? Directory.systemTemp.createTempSync('today-setup-')
          : Directory(directory);
      final artifacts = await captureCatchWidget(
        tester,
        id: id,
        builder: _newHost,
        outputDirectory: output,
        device: device,
        textScale: device == large ? 3.1 : 1,
        themes: const [CaptureTheme.light],
      );
      expect(artifacts.single.file.existsSync(), isTrue);
      expect(tester.takeException(), isNull);
      if (directory.isEmpty) output.deleteSync(recursive: true);
    });
  }
}

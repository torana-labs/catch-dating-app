import 'package:catch_host_app/routing/host_router.dart';
import 'package:catch_pages/frame/routing/router_frame.dart';
import 'package:catch_platform/app_config.dart';
import 'package:catch_platform/routing/route_contract.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/catch_test_fonts.dart';
import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod/misc.dart' show Override;
import 'package:shared_preferences/shared_preferences.dart';

import '../ui_captures/shared/door_capture.dart';
import '../ui_captures/shared/host_routed_shell_capture.dart';

/// The door in the Host app's own router and shell, where the sidebar takes
/// part of a wide window.
Future<void> _pumpDoor(WidgetTester tester, Size size) async {
  SharedPreferences.setMockInitialValues({});
  AppConfig.configureEntrypointRole(AppRole.host);
  addTearDown(AppConfig.resetEntrypointRoleOverrideForTesting);
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  addTearDown(tester.view.reset);
  final location = Routes.hostEventRosterScreen.path
      .replaceFirst(':organizerId', doorEvent.organizerId)
      .replaceFirst(':eventId', doorEvent.id);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
        ...hostOperationsProviderOverrides(),
        // Without who is signed in and the connection: the shell has them.
        ...doorCaptureOverrides().skip(2),
        initialAppLocationProvider.overrideWith((ref) => location),
      ].cast<Override>(),
      child: Consumer(
        builder: (context, ref, _) => MaterialApp.router(
          theme: AppTheme.light,
          routerConfig: ref.watch(hostGoRouterProvider),
          builder: catchNoticeOverlayBuilder,
        ),
      ),
    ),
  );
  await pumpFeatureUi(tester);
}

void main() {
  // The sidebar's labels need the app's own font to fit.
  setUpAll(loadCatchTestFonts);

  for (final size in const [
    Size(1024, 768),
    Size(1194, 834),
    Size(1440, 900),
  ]) {
    testWidgets(
      'beside the sidebar at ${size.width} the door shows its guests',
      (tester) async {
        await _pumpDoor(tester, size);
        expect(tester.takeException(), isNull);
        expect(find.text('Dev Patel').hitTestable(), findsOneWidget);
      },
    );
  }
}

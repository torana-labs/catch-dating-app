import 'dart:io';

import 'package:catch_test_support/design_fixtures/host_operations_fixtures.dart';
import 'package:catch_test_support/ui_captures/shared/host_shell_capture_overrides.dart';
import 'package:catch_test_support/ui_captures/support/capture_device.dart';
import 'package:catch_test_support/ui_captures/support/capture_pump.dart';
import 'package:catch_test_support/ui_captures/support/page_scroll_probe.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/hosts/people/people_captures.dart';
import 'host_capture_catalog.dart';
import 'shared/host_routed_shell_capture.dart';

/// Every Host tab root, in the real shell on an iPhone, where the tab bar
/// floats over the page: the page scrolls once and ends clear of the bar
/// (docs/app_architecture.md, one page-scroll owner).
void main() {
  final roots = <String, ScreenCaptureEntry Function()>{
    'Today': () => findScreenCapture('host_today_phone'),
    'Events': () => findScreenCapture('host_home_events_list'),
    'People': () => ScreenCaptureEntry(
      id: 'host_people_tab',
      routeIds: const <String>['hostAudienceScreen'],
      device: CaptureDevice.iphone17Pro,
      providerOverrides: [
        ...hostShellCaptureOverrides(HostOperationsFixtures.hostUid),
        ...hostPeopleCaptureOverrides(),
      ],
      builder: (context) => HostRoutedShellCapture(
        initialLocation: '/host/audience',
        activeIndex: 2,
        child: hostPeopleCapture(),
      ),
    ),
    'Organizer': () => findScreenCapture('host_organizer_tab_phone'),
  };

  for (final MapEntry(key: tab, value: entryOf) in roots.entries) {
    testWidgets(
      'the $tab tab scrolls its page once, clear of the floating bar',
      (tester) async {
        final entry = entryOf();
        final output = Directory.systemTemp.createTempSync('host_tab_root_');
        addTearDown(() => output.deleteSync(recursive: true));
        await captureCatchWidget(
          tester,
          id: entry.id,
          builder: entry.builder,
          providerOverrides: entry.providerOverrides,
          precache: entry.precache,
          device: CaptureDevice.iphone17Pro,
          disableAnimations: true,
          themes: const [CaptureTheme.dark],
          outputDirectory: output,
          cleanup: entry.cleanup,
          drive: (tester) async {
            await entry.drive?.call(tester);
            await expectOnePageScrollOwner(tester);
          },
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  }
}

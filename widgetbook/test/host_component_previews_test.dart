import 'package:catch_host_app/events/roster/host_operational_roster_section.dart';
import 'package:catch_host_app/events/roster/host_runtime_claim_section.dart';
import 'package:catch_host_app/live/formats/host_event_live_location_field.dart';
import 'package:catch_platform/theme/app_theme.dart';
import 'package:catch_test_support/test_pump_helpers.dart';
import 'package:catch_ui/catch_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:widgetbook_workspace/hosts/host_booking_provider_use_cases.dart';
import 'package:widgetbook_workspace/hosts/operations/manage_components.dart';

// Each case renders offline: stateful owners read only their preview overrides.
void main() {
  final cases = <(WidgetBuilder, Type, int)>[
    (hostAddGuestsBodyStates, HostAddGuestsBody, 4),
    (hostOperationalRosterBodyState, HostAddGuestsBody, 1),
    (hostRuntimeClaimSectionState, HostRuntimeClaimSection, 1),
    (hostEventLiveLocationFieldStates, CatchSettingRow, 1),
  ];
  for (final (index, (builder, type, count)) in cases.indexed) {
    testWidgets('case $index: $type renders offline', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(520, 2400);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      // Tickers stay on, as in Widgetbook: async boundaries animate their reveal.
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Builder(builder: builder),
        ),
      );
      // Settle the overridden streams and futures behind stateful owners. The
      // import that is running spins for as long as it runs.
      await pumpFeatureUiFor(tester, const Duration(seconds: 2));
      expect(tester.takeException(), isNull);
      expect(
        find.byType(type, skipOffstage: false),
        findsAtLeastNWidgets(count),
      );
      if (builder == hostEventLiveLocationFieldStates) {
        expect(
          find.descendant(
            of: find.byType(HostEventLiveLocationField),
            matching: find.byType(CatchSettingRow),
          ),
          findsOneWidget,
        );
      }
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  }
}
